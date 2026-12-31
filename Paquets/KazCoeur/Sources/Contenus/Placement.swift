import ReglesEchecs

/// Domaines sondés par le test de placement.
public enum DomainePlacement: String, Sendable, Codable, CaseIterable, Identifiable {
    case regles, tactique, calcul, strategie, finales, ouvertures
    public var id: String { rawValue }
    public var nom: String {
        switch self {
        case .regles: "Règles"
        case .tactique: "Tactique"
        case .calcul: "Calcul"
        case .strategie: "Stratégie"
        case .finales: "Finales"
        case .ouvertures: "Ouvertures"
        }
    }
    /// Thèmes de puzzles, tirés dans la base classée.
    public var themes: [String] {
        switch self {
        case .tactique: ["fork", "pin", "skewer", "discoveredAttack", "hangingPiece", "backRankMate"]
        case .calcul: ["mateIn2", "mateIn3", "quietMove", "deflection", "sacrifice"]
        case .finales: ["pawnEndgame", "rookEndgame"]
        case .regles, .strategie, .ouvertures: []
        }
    }
    /// Leçons dont les exercices servent de questions.
    public var lecons: [String] {
        switch self {
        case .regles: ["dame-roi", "cavalier", "pion", "echec", "mat", "pat", "coups-speciaux"]
        case .strategie: ["valeur", "echanges", "compter", "pion-isole", "pions-doubles", "bon-mauvais-fou", "paire-de-fous", "majorite", "plan", "prophylaxie", "transformer", "desequilibres"]
        case .ouvertures: ["centre", "developpement", "berger", "repertoire"]
        case .finales: ["carre", "opposition", "lucena", "philidor", "dame-contre-pion"]
        case .tactique, .calcul: []
        }
    }
    /// Ordre des questions. Les règles ne sont posées qu'à un joueur qui débute.
    public static func suite(debutant: Bool) -> [DomainePlacement] {
        debutant ? [.regles, .tactique, .regles, .ouvertures, .strategie, .calcul, .finales, .tactique] : [.tactique, .calcul, .strategie, .finales, .ouvertures, .tactique, .calcul, .strategie]
    }
}

/// Question du test : un exercice et sa difficulté sur l'échelle de l'app.
public struct QuestionPlacement: Sendable, Hashable {
    public var domaine: DomainePlacement
    public var exercice: Exercice
    public var difficulte: Double
    /// Probabilité de réussir au hasard.
    public var hasard: Double
    public var cle: String
    /// Puzzle d'origine et ses thèmes, pour nourrir le profil.
    public var puzzle: Puzzle?

    /// Difficulté indicative d'une leçon : niveau 1 à 500, niveau 6 à 2 000.
    public static func difficulte(_ n: NiveauParcours) -> Double { 200 + 300 * Double(n.rawValue) }

    /// Questions tirées des leçons, la difficulté la plus proche d'abord.
    public static func lecons(_ d: DomainePlacement, autour cible: Double, exclus: Set<String>) -> [QuestionPlacement] {
        d.lecons.compactMap { Contenus.lecon($0) }.flatMap { l in
            l.exercices.enumerated().compactMap { i, e -> QuestionPlacement? in
                let cle = "\(l.id)-\(i)"
                guard e.type == .coup || e.type == .qcm, !exclus.contains(cle) else { return nil }
                return QuestionPlacement(domaine: d, exercice: e, difficulte: difficulte(l.niveau), hasard: e.type == .qcm ? 1 / Double(max(2, e.choix?.count ?? 3)) : 0.05, cle: cle)
            }
        }.sorted { (abs($0.difficulte - cible), $0.cle) < (abs($1.difficulte - cible), $1.cle) }
    }
    public init(domaine: DomainePlacement, exercice: Exercice, difficulte: Double, hasard: Double, cle: String) {
        self.domaine = domaine; self.exercice = exercice; self.difficulte = difficulte; self.hasard = hasard; self.cle = cle
    }
    public init(domaine: DomainePlacement, puzzle p: Puzzle) {
        self.init(domaine: domaine, exercice: Exercice(puzzle: p), difficulte: Double(p.classement), hasard: 0.05, cle: p.id)
        puzzle = p
    }
}

extension Exercice {
    /// Un puzzle présenté comme un exercice de leçon.
    public init(puzzle p: Puzzle) {
        self.init(type: .coup, consigne: p.camp == .blanc ? "Aux Blancs de jouer : trouve le meilleur coup." : "Aux Noirs de jouer : trouve le meilleur coup.", explication: "La suite complète compte : le premier coup ne suffit pas toujours.",
                  fen: p.depart.fen, solution: p.solution.map(\.uci), source: p.id)
    }
}
