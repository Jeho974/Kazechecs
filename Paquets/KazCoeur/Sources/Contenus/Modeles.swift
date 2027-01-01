import Foundation
import ReglesEchecs

/// Les six niveaux du parcours.
public enum NiveauParcours: Int, Sendable, Codable, CaseIterable, Identifiable {
    case decouverte = 1, debutant, intermediaire, club, confirme, avance
    public var id: Int { rawValue }
    public var nom: String {
        switch self {
        case .decouverte: "Découverte"
        case .debutant: "Débutant"
        case .intermediaire: "Intermédiaire"
        case .club: "Club"
        case .confirme: "Confirmé"
        case .avance: "Avancé"
        }
    }
    public var resume: String {
        switch self {
        case .decouverte: "L'échiquier, les pièces, l'échec et le mat."
        case .debutant: "Ne plus donner de pièces, mater, bien débuter."
        case .intermediaire: "Les grands motifs tactiques et le calcul."
        case .club: "Structures de pions, cases, lignes et plans."
        case .confirme: "Attaque, sacrifices, défense et technique."
        case .avance: "Calcul long, finales théoriques, répertoire."
        }
    }
}

public struct Exercice: Sendable, Codable, Hashable {
    public enum Genre: String, Sendable, Codable { case coup, cases, qcm, jouer }
    public enum Objectif: String, Sendable, Codable {
        case mat, gain, promotion, nulle
        public var texte: String {
            switch self {
            case .mat: "Donne mat"
            case .gain: "Gagne"
            case .promotion: "Fais une dame"
            case .nulle: "Tiens la nulle"
            }
        }
    }
    public var type: Genre
    public var consigne: String
    public var explication: String
    public var fen: String?
    /// `coup` : suite UCI, les rangs pairs sont ceux de l'élève.
    public var solution: [String]?
    /// `coup` : autres premiers coups également justes.
    public var acceptes: [String]?
    public var strategique: Bool?
    public var cases: [String]?
    public var controle: String?
    public var choix: [String]?
    public var bonne: Int?
    public var objectif: Objectif?
    public var coupsMax: Int?
    /// Identifiant du puzzle Lichess d'origine.
    public var source: String?

    public var position: Position? { fen.flatMap { try? Position(fen: $0) } }
    public var coups: [Coup] { (solution ?? []).compactMap { Coup(uci: $0) } }
    public var casesAttendues: Set<Case> { Set((cases ?? []).compactMap { Case($0) }) }
}

public struct Lecon: Sendable, Codable, Identifiable, Hashable {
    public struct Demonstration: Sendable, Codable, Hashable {
        public struct Etape: Sendable, Codable, Hashable {
            public var coup: String
            public var texte: String
            public var faute: Bool?
        }
        public var fen: String
        public var etapes: [Etape]
    }
    public var id: String
    public var niveau: NiveauParcours
    public var titre: String
    public var objectif: String
    public var explication: [String]
    public var demonstration: Demonstration
    public var exercices: [Exercice]
    public var erreurFrequente: String
    public var recapitulatif: [String]
    public var termes: [String]
    /// Exercices neufs du test de validation ; absents quand aucun puzzle ne correspond à la leçon.
    public var test: [Exercice]?
    /// Leçon ajoutée après la version 1.0.0 : elle ne retarde pas l'ouverture du niveau suivant.
    public var complement: Bool?
    public var estComplement: Bool { complement == true }
    /// Le test est inédit ; sinon il reprend les exercices de la leçon.
    public var testInedit: Bool { !(test ?? []).isEmpty }

    /// Trois exercices pour valider la leçon. Une partie contre le moteur serait trop longue ici.
    public var validation: [Exercice] { testInedit ? test! : Array(exercices.filter { $0.type != .jouer }.suffix(3)) }
    /// Trois exercices de révision, différents d'une fois à l'autre.
    public func revision(tour: Int) -> [Exercice] {
        let l = exercices.filter { $0.type != .jouer } + (test ?? [])
        guard l.count > 3 else { return l }
        // Un pas premier avec la longueur parcourt tous les exercices avant de recommencer.
        let n = l.count, pas = (2...n).first { Self.pgcd($0, n) == 1 } ?? 1
        return (0..<3).map { (i: Int) -> Exercice in l[((tour * 3 + i) * pas) % n] }
    }
    private static func pgcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : pgcd(b, a % b) }
}

public struct Finale: Sendable, Codable, Identifiable, Hashable {
    public var id: String
    public var nom: String
    public var famille: String
    public var fen: String
    public var objectif: Exercice.Objectif
    public var but: String
    public var methode: [String]
    public var coupsMax: Int
    public var lecon: String?
    public var position: Position { try! Position(fen: fen) }
}

public struct Ouverture: Sendable, Codable, Identifiable, Hashable {
    public struct Ligne: Sendable, Codable, Hashable, Identifiable {
        public var id: String { nom }
        public var nom: String
        public var coups: [String]
        /// Commentaires indexés par numéro de demi-coup, à partir de 1.
        public var notes: [String: String]
        /// Camp qui profite du piège.
        public var piege: String?
        public func note(_ demiCoup: Int) -> String? { notes[String(demiCoup)] }
        public var partie: Partie { Partie(coupsUCI: coups)! }
    }
    public var id: String
    public var nom: String
    public var famille: String
    public var camp: String
    public var eco: String
    public var idee: String
    public var planBlancs: [String]
    public var planNoirs: [String]
    public var lignes: [Ligne]
    /// Fiche : niveau conseillé, origine, erreurs, cases à surveiller, suite et parties illustratives.
    public var niveau: NiveauParcours
    public var origine: String
    public var erreurs: [String]
    public var cases: [String]
    public var suite: String
    public var parties: [String]
    /// Lignes à s'entraîner : un piège où ton camp se trompe n'en fait pas partie.
    public var lignesUtiles: [Ligne] { lignes.filter { $0.piege == nil || $0.piege == (couleur == .blanc ? "blancs" : "noirs") } }
    public var couleur: Couleur { camp == "blanc" ? .blanc : .noir }
}

public struct PartieCelebre: Sendable, Codable, Identifiable, Hashable {
    public var id: String
    public var titre: String
    public var blancs: String
    public var noirs: String
    public var lieu: String
    public var annee: Int
    public var resultat: String
    public var presentation: String
    public var coups: [String]
    public var notes: [String: String]
    public var theme: String
    /// Demi-coups (à partir de 1) à retrouver : le coup du vainqueur y est nettement le meilleur, d'après Stockfish.
    public var trouver: [Int]
    public func note(_ demiCoup: Int) -> String? { notes[String(demiCoup)] }
    public var partie: Partie { Partie(coupsUCI: coups)! }
}

public struct Terme: Sendable, Codable, Identifiable, Hashable {
    public var id: String { terme }
    public var terme: String
    public var definition: String
    public var lecons: [String]
}

/// Contenus pédagogiques embarqués, chargés une seule fois à la demande.
public enum Contenus {
    private static func charger<T: Decodable>(_ nom: String) -> T {
        let u = Bundle.module.url(forResource: nom, withExtension: "json", subdirectory: "Ressources")!
        return try! JSONDecoder().decode(T.self, from: Data(contentsOf: u))
    }
    public static let lecons: [Lecon] = charger("lecons")
    public static let finales: [Finale] = charger("finales")
    public static let ouvertures: [Ouverture] = charger("ouvertures")
    public static let celebres: [PartieCelebre] = charger("celebres")
    public static let glossaire: [Terme] = charger("glossaire")
    private static let parId = Dictionary(uniqueKeysWithValues: lecons.map { ($0.id, $0) })

    public static func lecon(_ id: String) -> Lecon? { parId[id] }
    public static func lecons(_ n: NiveauParcours) -> [Lecon] { lecons.filter { $0.niveau == n } }
    public static func terme(_ t: String) -> Terme? { glossaire.first { $0.terme == t } }
}
