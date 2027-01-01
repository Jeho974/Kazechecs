import Foundation
import Moteurs
import ReglesEchecs

/// Les dix-sept compétences suivies.
public enum Competence: String, Sendable, Codable, CaseIterable, Identifiable {
    case vision, developpement, centre, roi, tactique, calcul, defense, attaque, positionnement, pions
    case temps, ouvertures, milieu, finales, conversion, menaces, precision
    public var id: String { rawValue }

    public var nom: String {
        switch self {
        case .vision: "Vision de l'échiquier"
        case .developpement: "Développement"
        case .centre: "Contrôle du centre"
        case .roi: "Sécurité du roi"
        case .tactique: "Tactique"
        case .calcul: "Calcul"
        case .defense: "Défense"
        case .attaque: "Attaque"
        case .positionnement: "Jeu positionnel"
        case .pions: "Structure de pions"
        case .temps: "Gestion du temps"
        case .ouvertures: "Ouvertures"
        case .milieu: "Milieu de partie"
        case .finales: "Finales"
        case .conversion: "Conversion d'un avantage"
        case .menaces: "Détection des menaces"
        case .precision: "Précision"
        }
    }
    /// Ce que le score mesure, en clair.
    public var mesure: String {
        switch self {
        case .vision: "Parties où tu n'as laissé aucune pièce en prise."
        case .developpement: "Parties où, au dixième coup, tu as roqué et sorti au moins deux cavaliers ou fous."
        case .centre: "Parties où, au dixième coup, tu contrôles le centre au moins autant que l'adversaire."
        case .roi: "Parties où ton roi garde un abri pendant tout le milieu de jeu."
        case .tactique: "Difficulté des puzzles que tu réussis."
        case .calcul: "Difficulté des puzzles longs que tu réussis : mats en 3 et plus, coups calmes, sacrifices."
        case .defense: "Qualité de tes coups quand tu es moins bien, et puzzles de défense."
        case .attaque: "Difficulté des puzzles d'attaque du roi que tu réussis."
        case .positionnement: "Qualité de tes coups quand la position est calme et équilibrée."
        case .pions: "Qualité de tes coups de pion après l'ouverture."
        case .temps: "Parties chronométrées jouées sans erreur à court de temps."
        case .ouvertures: "Qualité de tes coups dans l'ouverture."
        case .milieu: "Qualité de tes coups en milieu de partie."
        case .finales: "Qualité de tes coups en finale, et finales théoriques réussies."
        case .conversion: "Parties gagnées parmi celles où tu avais un net avantage."
        case .menaces: "Qualité de tes réponses quand l'adversaire menace un mat ou une pièce."
        case .precision: "Précision moyenne de tes parties analysées."
        }
    }
    static let themesCalcul: Set = ["mateIn3", "mateIn4", "mateIn5", "quietMove", "sacrifice", "intermezzo", "zugzwang"]
    static let themesAttaque: Set = ["kingsideAttack", "queensideAttack", "attackingF2F7", "exposedKing", "mateIn1", "mateIn2", "mateIn3", "mateIn4", "mateIn5"]
}

/// Un fait mesuré, rattaché à une compétence.
public struct Preuve: Sendable, Hashable {
    public enum Genre: Sendable, Hashable {
        /// Qualité d'un coup joué, de 0 à 100.
        case position(Double)
        /// Partie entière, de 0 à 100.
        case partie(Double)
        case exercice(difficulte: Double, reussi: Bool)
    }
    public var competence: Competence
    public var date: Date
    public var genre: Genre
    public init(_ c: Competence, _ d: Date, _ g: Genre) { competence = c; date = d; genre = g }
}

public struct ScoreCompetence: Sendable, Hashable, Identifiable {
    public enum Fiabilite: String, Sendable, Hashable { case faible, moyenne, bonne
        public var nom: String { switch self { case .faible: "Fiabilité faible"; case .moyenne: "Fiabilité moyenne"; case .bonne: "Bonne fiabilité" } }
    }
    public var id: Competence { competence }
    public var competence: Competence
    /// De 0 à 100 ; `nil` tant que les données ne suffisent pas.
    public var score: Double?
    /// De 0 à 1.
    public var confiance: Double
    public var exercices: Int
    public var positions: Int
    public var parties: Int
    /// Écart entre la moitié récente et la moitié ancienne des données, si chacune suffit.
    public var evolution: Double?
    public var derniere: Date?
    public var fiabilite: Fiabilite { confiance < 0.4 ? .faible : confiance < 0.7 ? .moyenne : .bonne }
    /// Plus le score est bas et sûr, plus il est utile d'y travailler.
    public var priorite: Double { score.map { (100 - $0) * confiance } ?? 0 }
}

public enum ProfilCompetences {
    /// Données minimales pour donner un score.
    static let minimum = (parties: 3, positions: 15, exercices: 6)

    public static func calculer(_ preuves: [Preuve]) -> [ScoreCompetence] {
        let g = Dictionary(grouping: preuves, by: \.competence)
        return Competence.allCases.map { score($0, (g[$0] ?? []).sorted { $0.date < $1.date }) }
    }
    private static func score(_ c: Competence, _ l: [Preuve]) -> ScoreCompetence {
        let v = valeur(l), k = l.count / 2, a = valeur(Array(l.prefix(k))).score, b = valeur(Array(l.suffix(l.count - k))).score
        var s = ScoreCompetence(competence: c, score: v.score, confiance: v.score == nil ? 0 : v.confiance, exercices: 0, positions: 0, parties: 0, derniere: l.last?.date)
        for p in l { switch p.genre { case .exercice: s.exercices += 1; case .position: s.positions += 1; case .partie: s.parties += 1 } }
        if let a, let b { s.evolution = b - a }
        return s
    }
    private static func valeur(_ l: [Preuve]) -> (score: Double?, confiance: Double) {
        var parties: [Double] = [], positions: [Double] = [], ex: [(Double, Bool)] = []
        for p in l { switch p.genre { case .partie(let v): parties.append(v); case .position(let v): positions.append(v); case .exercice(let d, let r): ex.append((d, r)) } }
        var sources: [(score: Double, poids: Double)] = []
        func confiance(_ n: Int, _ k: Double) -> Double { Double(n) / (Double(n) + k) }
        if parties.count >= minimum.parties { sources.append((parties.reduce(0, +) / Double(parties.count), confiance(parties.count, 6))) }
        if positions.count >= minimum.positions { sources.append((positions.reduce(0, +) / Double(positions.count), confiance(positions.count, 60))) }
        if ex.count >= minimum.exercices { sources.append((echelle(performance(ex)), confiance(ex.count, 20))) }
        guard !sources.isEmpty else { return (nil, 0) }
        let t = sources.reduce(0) { $0 + $1.poids }
        return (min(100, max(0, sources.reduce(0) { $0 + $1.score * $1.poids } / t)), min(1, 1 - sources.reduce(1) { $0 * (1 - $1.poids) }))
    }
    /// Niveau auquel ces exercices seraient réussis une fois sur deux, avec un essai fictif de chaque côté.
    static func performance(_ l: [(Double, Bool)]) -> Double {
        let n = Double(l.count), r = Double(l.count { $0.1 })
        return l.reduce(0) { $0 + $1.0 } / n + 400 * log10((r + 1) / (n - r + 1))
    }
    /// Échelle interne : 400 donne 0, 2 400 donne 100.
    static func echelle(_ niveau: Double) -> Double { min(100, max(0, (niveau - 400) / 20)) }

    /// Preuves apportées par un puzzle.
    public static func puzzle(themes: [String], difficulte: Double, reussi: Bool, date: Date) -> [Preuve] {
        let t = Set(themes), g = Preuve.Genre.exercice(difficulte: difficulte, reussi: reussi)
        var c: [Competence] = [.tactique]
        if !t.isDisjoint(with: Competence.themesCalcul) { c.append(.calcul) }
        if !t.isDisjoint(with: Competence.themesAttaque) { c.append(.attaque) }
        if t.contains("defensiveMove") { c.append(.defense) }
        if t.contains(where: { $0.lowercased().hasSuffix("endgame") }) { c.append(.finales) }
        return c.map { Preuve($0, date, g) }
    }
}

/// Partie analysée, vue par le joueur.
public struct PartieObservee: Sendable {
    public var date: Date
    public var camp: Couleur
    public var coups: [CoupAnalyse]
    public var precision: Double?
    /// 1 gagnée, ½ nulle, 0 perdue.
    public var resultat: Double?
    /// Secondes restantes après chaque demi-coup, et temps de départ.
    public var restants: [Double]?
    public var tempsDepart: Double
    public init(date: Date, camp: Couleur, coups: [CoupAnalyse], precision: Double?, resultat: Double?, restants: [Double]? = nil, tempsDepart: Double = 0) {
        self.date = date; self.camp = camp; self.coups = coups; self.precision = precision; self.resultat = resultat; self.restants = restants; self.tempsDepart = tempsDepart
    }

    private func temps(_ c: CoupAnalyse) -> (reste: Double, depart: Double)? {
        guard let r = restants, r.indices.contains(c.indice), tempsDepart > 0 else { return nil }
        return (r[c.indice], tempsDepart)
    }
    /// Erreurs reconnues chez le joueur, avec le demi-coup et la perte.
    public var erreurs: [(indice: Int, erreur: ErreurReconnue, perte: Double)] {
        coups.filter { $0.couleur == camp }.flatMap { c in DetecteurErreurs.reconnaitre(c, temps: temps(c)).map { (c.indice, $0, c.perte) } }
    }

    public var preuves: [Preuve] {
        // Les coups de théorie et les coups forcés ne disent rien du joueur.
        let miens = coups.filter { $0.couleur == camp }, choisis = miens.filter { $0.qualite != .theorie && $0.qualite != .force }
        var l: [Preuve] = []
        func ajouter(_ c: Competence, _ g: Preuve.Genre) { l.append(Preuve(c, date, g)) }
        func partie(_ c: Competence, _ ok: Bool) { ajouter(c, .partie(ok ? 100 : 0)) }
        let e = erreurs

        for c in choisis {
            let v = Preuve.Genre.position(Precision.coup(perte: c.perte)), p = c.position
            switch c.phase { case .ouverture: ajouter(.ouvertures, v); case .milieu: ajouter(.milieu, v); case .finale: ajouter(.finales, v) }
            if c.avant.mat == nil, (0.12..<0.38).contains(c.avant.probabiliteDeGain) { ajouter(.defense, v) }
            if c.phase != .ouverture, p.type(sur: c.coup.depart) == .pion { ajouter(.pions, v) }
            if c.phase == .milieu, (0.35...0.65).contains(c.avant.probabiliteDeGain), let b = c.meilleure.first, p.estLegal(b), p.pieceCapturee(par: b) == nil, !p.apres(b).echec, !p.echec { ajouter(.positionnement, v) }
            if (Menace.contre(camp, dans: p) ?? []).contains(where: { $0.nature == .mat || DetecteurErreurs.gain($0) >= DetecteurErreurs.serieux }) { ajouter(.menaces, v) }
        }
        guard miens.count >= 10 else { return l }
        partie(.vision, !e.contains { $0.erreur.faiblesse == .pieceEnPrise })
        if let p = precision { ajouter(.precision, .partie(p)) }
        // Position après le dixième coup du joueur, si la partie part de la position habituelle.
        if coups.first?.position == .initiale {
            let d = miens[9], q = d.position.apres(d.coup)
            let roque = miens.prefix(10).contains { $0.position.estRoque($0.coup) }
            partie(.developpement, roque && DetecteurErreurs.nonDeveloppees(camp, q) <= 2)
            partie(.centre, Self.centre(camp, q) >= Self.centre(camp.adverse, q))
        }
        let milieu = miens.filter { $0.phase == .milieu }
        if milieu.count >= 5 { partie(.roi, milieu.count { Detecteurs.roiExpose(camp, dans: $0.position) } * 10 <= milieu.count) }
        if restants != nil, tempsDepart > 0 { partie(.temps, !e.contains { $0.erreur.faiblesse == .tempsPresse }) }
        if let r = resultat, miens.contains(where: { $0.avant.probabiliteDeGain >= 0.8 }) { ajouter(.conversion, .partie(r * 100)) }
        return l
    }
    /// Cases centrales occupées par un pion (deux points) ou attaquées (un point par attaquant).
    static func centre(_ c: Couleur, _ p: Position) -> Int {
        ["d4", "e4", "d5", "e5"].compactMap { Case($0) }.reduce(0) { $0 + p.attaquants(de: $1, par: c).nonzeroBitCount + (p[$1] == Piece(.pion, c) ? 2 : 0) }
    }
}

extension CoupAnalyse {
    /// Coup relu depuis un bilan enregistré.
    public init(indice: Int, position: Position, coup: Coup, avant: Evaluation, apres: Evaluation, meilleure: [Coup], refutation: [Coup], perte: Double, qualite: QualiteCoup, phase: PhaseJeu,
                humainJoue: Double? = nil, humainMeilleur: Double? = nil) {
        self.indice = indice; self.position = position; self.coup = coup; self.avant = avant; self.apres = apres; self.meilleure = meilleure; self.refutation = refutation
        self.perte = perte; self.qualite = qualite; self.phase = phase; self.humainJoue = humainJoue; self.humainMeilleur = humainMeilleur
    }
}
