import Coach
import Contenus
import Foundation
import Moteurs
import Observation
import Progression
import ReglesEchecs

/// Faute du joueur dans une partie analysée, prête à être rejouée.
nonisolated struct FauteJoueur: Sendable, Identifiable {
    /// Même identifiant que la carte de révision.
    var id: String
    var partie: String
    var titre: String
    var date: Date
    var indice: Int
    var position: Position
    var joue: Coup?
    var solution: [Coup]
    var reconnues: [ErreurReconnue]
    var exercices: [ExerciceErreur]
    var difficulte: Int?
    /// Absente si la partie d'origine a été supprimée.
    var analyse: CoupAnalyse?

    static func id(_ partie: String, _ indice: Int) -> String { "erreur-\(partie)-\(indice)" }
}

/// Faute et sa carte de révision.
nonisolated struct ErreurSuivie: Identifiable {
    var id: String { faute.id }
    var faute: FauteJoueur
    var carte: Revision
}

nonisolated extension PartieJouee {
    /// Temps restant après chaque coup, si la partie était chronométrée.
    var rythme: (restants: [Double], depart: Double)? {
        guard let t = temps, t.count == coups.split(separator: " ").count else { return nil }
        let c = cadence.split(separator: "+").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard c.count == 2, c[0] > 0 else { return nil }
        return (Rythme.restants(t, depart: c[0] * 60, increment: c[1]), c[0] * 60)
    }
    /// Coups relus depuis le bilan enregistré.
    var coupsAnalyses: [CoupAnalyse] {
        guard let b = bilan else { return [] }
        let g = partie
        return b.coups.compactMap { c in
            guard g.coups.indices.contains(c.indice) else { return nil }
            let l = c.lignes
            return CoupAnalyse(indice: c.indice, position: g.positions[c.indice], coup: g.coups[c.indice], avant: c.avant, apres: c.apres, meilleure: l.meilleure, refutation: l.refutation,
                               perte: c.perte, qualite: c.qualite, phase: c.phase, humainJoue: c.humainJoue, humainMeilleur: c.humainMeilleur)
        }
    }
}

/// Profil de compétences et habitudes, calculés en arrière-plan à partir des parties analysées et des puzzles.
/// Rien n'est enregistré : tout se recalcule depuis les données du joueur.
@Observable
final class SuiviJoueur {
    static let commun = SuiviJoueur()
    private(set) var competences: [ScoreCompetence] = ProfilCompetences.calculer([])
    private(set) var habitudes: [Habitude] = []
    private(set) var fautes: [String: FauteJoueur] = [:]
    private(set) var partiesAnalysees = 0
    private(set) var pret = false

    nonisolated struct Resultat: Sendable {
        var cle: Int
        var date: Date
        var erreurs: [(ErreurReconnue, perte: Double)]
        var preuves: [Preuve]
        var fautes: [FauteJoueur]
    }
    @ObservationIgnored private var cache: [String: Resultat] = [:]

    /// Change dès qu'une donnée utile au profil est ajoutée.
    var signature: [Int] {
        let m = Magasin.commun
        return [m.parties.count { $0.bilan != nil }, m.puzzles.count, m.finales.values.reduce(0) { $0 + $1.essais }]
    }

    func actualiser() async {
        let m = Magasin.commun
        // Les deux cents dernières, et toute partie dont une erreur est encore en révision.
        let suivies = Set(m.cartes.values.compactMap { c -> String? in if case .erreur(_, _, _, let id) = c.sujet { id } else { nil } })
        let analysees = m.parties.filter { $0.bilan != nil && $0.camp != nil }
        let l = analysees.enumerated().filter { $0.offset < 200 || suivies.contains($0.element.id) }.map(\.element), p = Array(m.puzzles.suffix(600)), f = Array(m.finales.values)
        let r = await Self.calculer(l, puzzles: p, finales: f, elo: Double(Profil.commun.elo), cache: cache)
        guard !Task.isCancelled else { return }
        cache = r.cache; competences = r.competences; habitudes = r.habitudes; partiesAnalysees = l.count
        fautes = Dictionary(r.cache.values.flatMap(\.fautes).map { ($0.id, $0) }) { a, _ in a }
        pret = true
    }

    @concurrent static func calculer(_ l: [PartieJouee], puzzles: [PuzzleFait], finales: [FinaleFaite], elo: Double, cache: [String: Resultat]) async
        -> (cache: [String: Resultat], competences: [ScoreCompetence], habitudes: [Habitude]) {
        var n: [String: Resultat] = [:]
        for p in l {
            guard !Task.isCancelled else { break }
            var h = Hasher(); h.combine(p.camp); h.combine(p.coups); h.combine(p.bilan?.coups.reduce(0) { $0 + $1.perte })
            let cle = h.finalize()
            n[p.id] = cache[p.id].flatMap { $0.cle == cle ? $0 : nil } ?? observer(p, cle: cle, elo: elo)
        }
        // Les plus récentes disent mieux ce qu'il faut travailler maintenant.
        let recentes = l.prefix(30).compactMap { n[$0.id] }
        var preuves = n.values.flatMap(\.preuves)
        for p in puzzles { preuves += ProfilCompetences.puzzle(themes: p.themes, difficulte: Double(p.classement), reussi: p.reussi, date: p.date) }
        let niveaux = Dictionary(Contenus.finales.map { f in (f.id, f.lecon.flatMap { Contenus.lecon($0)?.niveau } ?? .confirme) }) { a, _ in a }
        for f in finales {
            let d = QuestionPlacement.difficulte(niveaux[f.id] ?? .confirme)
            // Au plus cinq essais par finale : une seule position ne doit pas décider du score.
            let e = min(5, f.essais), ok = f.essais > 0 ? Int((Double(e * f.reussites) / Double(f.essais)).rounded()) : 0
            for i in 0..<e { preuves.append(Preuve(.finales, f.date, .exercice(difficulte: d, reussi: i < ok))) }
        }
        return (n, ProfilCompetences.calculer(preuves), Habitude.resumer(recentes.map { ($0.date, $0.erreurs) }))
    }
    nonisolated private static func observer(_ p: PartieJouee, cle: Int, elo: Double) -> Resultat {
        let camp = p.camp ?? .blanc, c = p.coupsAnalyses, r = p.rythme
        let o = PartieObservee(date: p.date, camp: camp, coups: c, precision: p.bilan?.precision(camp), resultat: p.score, restants: r?.restants, tempsDepart: r?.depart ?? 0)
        let e = o.erreurs, par = Dictionary(grouping: e, by: \.indice)
        let f = c.filter { $0.couleur == camp && $0.qualite.estFaute && !$0.meilleure.isEmpty }.map { a in
            FauteJoueur(id: FauteJoueur.id(p.id, a.indice), partie: p.id, titre: p.titre, date: p.date, indice: a.indice, position: a.position, joue: a.coup, solution: a.meilleure,
                        reconnues: (par[a.indice] ?? []).map(\.erreur), exercices: ExerciceErreur.possibles(a), difficulte: ExerciceErreur.difficulte(a, elo: elo), analyse: a)
        }
        return Resultat(cle: cle, date: p.date, erreurs: e.map { ($0.erreur, $0.perte) }, preuves: o.preuves, fautes: f)
    }

    /// Erreurs suivies en révision, la plus récente d'abord. Une carte dont la partie a disparu reste jouable.
    var mesErreurs: [ErreurSuivie] {
        Magasin.commun.cartes.values.compactMap { c -> ErreurSuivie? in
            guard case .erreur(let fen, let s, _, let id) = c.sujet else { return nil }
            if let f = fautes[c.id] { return .init(faute: f, carte: c) }
            guard let p = try? Position(fen: fen) else { return nil }
            let l = s.compactMap { Coup(uci: $0) }
            guard let b = l.first, p.estLegal(b) else { return nil }
            let g = Magasin.commun.parties.first { $0.id == id }
            return .init(faute: FauteJoueur(id: c.id, partie: id, titre: g?.titre ?? "", date: g?.date ?? .distantPast, indice: 0, position: p, joue: nil, solution: l, reconnues: [], exercices: [.meilleurCoup], difficulte: nil, analyse: nil), carte: c)
        }.sorted { ($0.faute.date, $0.faute.id) > ($1.faute.date, $1.faute.id) }
    }
    /// Points à travailler pour la séance : habitudes récurrentes, puis compétences faibles et sûres.
    var cibles: [CibleTravail] {
        let h = habitudes.filter(\.estRecurrente).prefix(3).map { Conseil.pour($0.faiblesse).cible }
        let c = competences.filter { ($0.score ?? 100) < 55 && $0.confiance >= 0.3 }.sorted { $0.priorite > $1.priorite }.prefix(3).map { Conseil.pour($0.competence).cible }
        return h + c
    }
}
