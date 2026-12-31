import Foundation

/// Nature d'une partie, et seule règle qui décide si elle compte dans le niveau du joueur.
public enum NaturePartie: String, Sendable, Codable, CaseIterable {
    case classee, entrainement, libre, position, importee, interrompue

    public init(aDeux: Bool, coach: Bool, assistee: Bool = false, positionChoisie: Bool, importee: Bool = false, erreurTechnique: Bool = false) {
        self = if importee { .importee } else if aDeux { .libre } else if erreurTechnique { .interrompue } else if positionChoisie { .position }
            else if coach || assistee { .entrainement } else { .classee }
    }
    public var compte: Bool { self == .classee }
    public var nom: String {
        switch self {
        case .classee: "Partie classée"
        case .entrainement: "Partie d'entraînement"
        case .libre: "Partie libre"
        case .position: "Position choisie"
        case .importee: "Partie importée"
        case .interrompue: "Partie interrompue"
        }
    }
    public var explication: String {
        switch self {
        case .classee: "Aucune aide : le résultat compte dans ton niveau."
        case .entrainement: "Le coach peut t'aider : le résultat ne compte pas dans ton niveau."
        case .libre: "Deux joueurs sur cet iPhone : le résultat ne compte pas dans ton niveau."
        case .position: "La partie ne part pas de la position initiale : le résultat ne compte pas dans ton niveau."
        case .importee: "Jouée ailleurs : le résultat ne compte pas dans ton niveau."
        case .interrompue: "Un moteur a eu un problème pendant la partie : le résultat ne compte pas dans ton niveau."
        }
    }
}
