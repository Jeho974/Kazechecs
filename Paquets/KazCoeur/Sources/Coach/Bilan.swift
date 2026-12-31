import Foundation
import Moteurs
import ReglesEchecs

/// Qualité d'un coup, mesurée par la probabilité de gain perdue.
public enum QualiteCoup: String, Sendable, Codable, CaseIterable {
    case theorie, brillant, meilleur, excellent, bon, imprecision, erreur, gaffe, force

    public var nom: String {
        switch self {
        case .theorie: "Théorie"
        case .brillant: "Brillant"
        case .meilleur: "Meilleur coup"
        case .excellent: "Excellent"
        case .bon: "Bon"
        case .imprecision: "Imprécision"
        case .erreur: "Erreur"
        case .gaffe: "Gaffe"
        case .force: "Coup forcé"
        }
    }
    public var estFaute: Bool { self == .imprecision || self == .erreur || self == .gaffe }
    /// Annotation PGN correspondante.
    public var nag: Int? {
        switch self { case .brillant: 3; case .imprecision: 6; case .erreur: 2; case .gaffe: 4; default: nil }
    }
}

public enum PhaseJeu: String, Sendable, Codable, CaseIterable {
    case ouverture, milieu, finale
    public var nom: String { switch self { case .ouverture: "Ouverture"; case .milieu: "Milieu de jeu"; case .finale: "Finale" } }

    public static func de(_ p: Position) -> PhaseJeu {
        let pieces = p.occupation.nonzeroBitCount - p.masque(.pion).nonzeroBitCount - 2
        if pieces <= 6 { return .finale }
        let fond = UInt64(0xFF), sommet = fond << 56
        let nonDev = ((p.masque(.cavalier) | p.masque(.fou)) & ((p.masque(.blanc) & fond) | (p.masque(.noir) & sommet))).nonzeroBitCount
        return p.numeroCoup <= 12 && pieces >= 11 && nonDev >= 2 ? .ouverture : .milieu
    }
}

public enum Classement {
    // Seuils en points de probabilité de gain (0…100).
    public static let excellent = 2.0, bon = 5.0, imprecision = 10.0, erreur = 15.0

    /// `avant` et `apres` : évaluations du point de vue du joueur qui vient de jouer.
    public static func perte(avant: Evaluation, apres: Evaluation) -> Double {
        max(0, (avant.probabiliteDeGain - apres.probabiliteDeGain) * 100)
    }
    public static func qualite(perte: Double, estMeilleur: Bool, estTheorie: Bool = false, estSacrifice: Bool = false,
                               coupsLegaux: Int = 20, ecartSecond: Double? = nil, avant: Evaluation) -> QualiteCoup {
        if estTheorie { return .theorie }
        if coupsLegaux == 1 { return .force }
        if estMeilleur || perte < 0.5 {
            // Brillant : sacrifice réel, seul bon coup, dans une position pas déjà gagnée d'avance.
            if estSacrifice, let e = ecartSecond, e >= imprecision, avant.probabiliteDeGain < 0.97 { return .brillant }
            return estMeilleur ? .meilleur : .excellent
        }
        if perte < excellent { return .excellent }
        if perte < bon { return .bon }
        if perte < imprecision { return .imprecision }
        if perte < erreur { return .erreur }
        return .gaffe
    }
    /// Le coup donne-t-il au moins une pièce mineure nette, selon le bilan statique des échanges ?
    public static func estSacrifice(_ c: Coup, dans p: Position) -> Bool {
        if Echanges.gain(c, dans: p) <= -200 { return true }
        let q = p.apres(c)
        let avant = Echanges.enPrise(p.trait, dans: p).first?.gain ?? 0
        return !q.echec && (Echanges.enPrise(p.trait, dans: q).first?.gain ?? 0) >= 250 && avant < 250
    }
}

/// Précision d'un joueur (0…100), selon la formule publiée par Lichess.
public enum Precision {
    public static func coup(perte: Double) -> Double {
        (103.1668100711649 * exp(-0.04354415386753951 * perte) - 3.166924740191411 + 1).clampe(0, 100)
    }
    /// `gains` : probabilités de gain des Blancs (0…100), position initiale comprise.
    public static func partie(gains: [Double], couleur: Couleur, premierTrait: Couleur = .blanc) -> Double? {
        let n = gains.count - 1
        guard n >= 2 else { return nil }
        let taille = min(max(n / 10, 2), 8)
        func ecartType(_ v: ArraySlice<Double>) -> Double {
            let m = v.reduce(0, +) / Double(v.count)
            return (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count)).squareRoot()
        }
        var coups: [(Double, Double)] = []
        for i in 0..<n {
            let camp = i % 2 == 0 ? premierTrait : premierTrait.adverse
            guard camp == couleur else { continue }
            let debut = max(0, min(i + 1 - taille / 2, gains.count - taille))
            let poids = ecartType(gains[debut..<min(gains.count, debut + taille)]).clampe(0.5, 12)
            let perte = camp == .blanc ? gains[i] - gains[i + 1] : gains[i + 1] - gains[i]
            coups.append((coup(perte: max(0, perte)), poids))
        }
        guard !coups.isEmpty else { return nil }
        let ponderee = coups.reduce(0) { $0 + $1.0 * $1.1 } / coups.reduce(0) { $0 + $1.1 }
        let harmonique = Double(coups.count) / coups.reduce(0) { $0 + 1 / max($1.0, 1) }
        return (ponderee + harmonique) / 2
    }
}

extension Double {
    func clampe(_ a: Double, _ b: Double) -> Double { Swift.min(Swift.max(self, a), b) }
}

/// Analyse d'un coup joué.
public struct CoupAnalyse: Sendable, Identifiable {
    public var id: Int { indice }
    public var indice: Int
    public var position: Position
    public var coup: Coup
    public var couleur: Couleur { position.trait }
    /// Évaluations du point de vue du joueur qui a joué le coup.
    public var avant: Evaluation
    public var apres: Evaluation
    /// Meilleure suite depuis la position de départ.
    public var meilleure: [Coup]
    /// Suite adverse attendue après le coup joué.
    public var refutation: [Coup]
    public var perte: Double
    public var qualite: QualiteCoup
    public var phase: PhaseJeu
    public var explication: Explication?
    /// Probabilités Maia (joueur du même niveau) du coup joué et du meilleur coup.
    public var humainJoue: Double?
    public var humainMeilleur: Double?
}

public struct BilanPartie: Sendable {
    public var coups: [CoupAnalyse]
    /// Évaluations de chaque position, du point de vue des Blancs.
    public var evaluations: [Evaluation]
    public var precisionBlancs: Double?
    public var precisionNoirs: Double?

    public func precision(_ c: Couleur) -> Double? { c == .blanc ? precisionBlancs : precisionNoirs }
    /// Moments clés : les pertes les plus lourdes, puis dans l'ordre de la partie.
    public func momentsCles(_ c: Couleur? = nil, max n: Int = 5) -> [CoupAnalyse] {
        coups.filter { (c == nil || $0.couleur == c) && ($0.qualite.estFaute || $0.qualite == .brillant) }
            .sorted { $0.perte > $1.perte }.prefix(n).sorted { $0.indice < $1.indice }
    }
    public func nombre(_ q: QualiteCoup, _ c: Couleur) -> Int { coups.count { $0.couleur == c && $0.qualite == q } }
    public func pertesParPhase(_ c: Couleur) -> [PhaseJeu: Double] {
        Dictionary(grouping: coups.filter { $0.couleur == c }, by: \.phase).mapValues { l in l.reduce(0) { $0 + $1.perte } / Double(l.count) }
    }
}

/// Analyse une partie entière avec un moteur de référence, et Maia pour le regard humain.
public struct Analyste: Sendable {
    let moteur: any MoteurEchecs
    let humain: (any PredicteurHumain)?
    let evaluer: (@Sendable (Partie, LimiteRecherche) async throws -> ResultatAnalyse)?
    /// - evaluer: remplace l'appel direct au moteur, par exemple pour céder la place à une recherche plus urgente.
    ///   Il doit fournir deux lignes par position.
    public init(moteur: any MoteurEchecs, humain: (any PredicteurHumain)? = nil,
                evaluer: (@Sendable (Partie, LimiteRecherche) async throws -> ResultatAnalyse)? = nil) {
        self.moteur = moteur; self.humain = humain; self.evaluer = evaluer
    }

    /// - limite: effort par position.
    /// - theorie: nombre de demi-coups reconnus comme théoriques.
    public func analyser(_ g: Partie, limite: LimiteRecherche = .noeuds(300_000), theorie: Int = 0, elo: [Couleur: Int] = [:], reglages: ReglagesMoteur = .init(),
                         progression: @Sendable (Double) -> Void = { _ in }) async throws -> BilanPartie {
        if evaluer == nil {
            await moteur.nouvellePartie()
            var r = reglages
            r.multiPV = 2; r.eloLimite = nil
            try await moteur.regler(r)
        }
        var resultats: [ResultatAnalyse] = []
        for i in g.positions.indices {
            try Task.checkCancellation()
            var h = Partie(depart: g.depart)
            for c in g.coups.prefix(i) { h.jouer(c) }
            if let evaluer { resultats.append(try await evaluer(h, limite)) } else { resultats.append(try await moteur.resultat(h, limite: limite)) }
            progression(Double(i + 1) / Double(g.positions.count))
        }
        /// Évaluation du camp au trait, positions terminales comprises.
        func eval(_ i: Int) -> Evaluation {
            let p = g.positions[i]
            if p.estMat { return Evaluation(centipions: -30000, mat: 0) }
            if p.coupsLegaux().isEmpty || p.materielInsuffisant { return Evaluation(centipions: 0) }
            return resultats[i].premiere?.evaluation ?? Evaluation(centipions: 0)
        }
        var analyses: [CoupAnalyse] = []
        for (i, c) in g.coups.enumerated() {
            let p = g.positions[i], avant = eval(i), apres = eval(i + 1).inverse
            let lignes = resultats[i].lignes
            let meilleur = lignes.first?.coups.first
            let perte = c == meilleur ? 0 : Classement.perte(avant: avant, apres: apres)
            let ecart = lignes.count > 1 ? Classement.perte(avant: lignes[0].evaluation, apres: lignes[1].evaluation) : nil
            let q = Classement.qualite(perte: perte, estMeilleur: c == meilleur, estTheorie: i < theorie && perte < Classement.imprecision,
                                       estSacrifice: Classement.estSacrifice(c, dans: p), coupsLegaux: p.coupsLegaux().count, ecartSecond: ecart, avant: avant)
            var a = CoupAnalyse(indice: i, position: p, coup: c, avant: avant, apres: apres, meilleure: lignes.first?.coups ?? [],
                                refutation: resultats[i + 1].premiere?.coups ?? [], perte: perte, qualite: q, phase: PhaseJeu.de(p))
            if q.estFaute {
                a.explication = Explicateur.expliquer(a)
                if let humain, let e = elo[p.trait] {
                    let m = try await humain.predire(Partie(prefixe: g, demiCoups: i), elo: e, eloAdverse: elo[p.trait.adverse] ?? e)
                    a.humainJoue = m.probabilite(c)
                    a.humainMeilleur = meilleur.map { m.probabilite($0) }
                }
            }
            analyses.append(a)
        }
        let evals = g.positions.indices.map { eval($0).pourBlancs(trait: g.positions[$0].trait) }
        let gains = evals.map { $0.probabiliteDeGain * 100 }
        return BilanPartie(coups: analyses, evaluations: evals,
                           precisionBlancs: Precision.partie(gains: gains, couleur: .blanc, premierTrait: g.depart.trait),
                           precisionNoirs: Precision.partie(gains: gains, couleur: .noir, premierTrait: g.depart.trait))
    }
}

extension Partie {
    /// Début de partie limité à un nombre de demi-coups.
    public init(prefixe g: Partie, demiCoups n: Int) {
        self.init(depart: g.depart)
        for c in g.coups.prefix(n) { jouer(c) }
    }
}

extension Evaluation {
    /// Un mat déjà donné (`mat == 0`) est perdu pour le camp au trait.
    var estPerdueParMat: Bool { mat.map { $0 <= 0 } ?? false }
}

extension CoupAnalyse {
    /// Coup envisagé pendant une partie, évalué avant et après.
    public init(essai c: Coup, dans p: Position, avant: LigneAnalyse, apres: LigneAnalyse, perte: Double) {
        self.init(indice: 0, position: p, coup: c, avant: avant.evaluation, apres: apres.evaluation.inverse, meilleure: avant.coups, refutation: apres.coups,
                  perte: perte, qualite: Classement.qualite(perte: perte, estMeilleur: c == avant.coups.first, avant: avant.evaluation), phase: PhaseJeu.de(p))
    }
}
