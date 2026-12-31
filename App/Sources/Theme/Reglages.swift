import ReglesEchecs
import SwiftUI

nonisolated enum Apparence: String, CaseIterable, Codable { case systeme, clair, sombre }

/// Préférences enregistrées dans `UserDefaults`.
@Observable
final class Reglages {
    static let commun = Reglages()
    private let d: UserDefaults

    var themeEchiquier: ThemeEchiquier { didSet { d.set(themeEchiquier.rawValue, forKey: "themeEchiquier") } }
    var jeuPieces: JeuPieces { didSet { d.set(jeuPieces.rawValue, forKey: "jeuPieces") } }
    var apparence: Apparence { didSet { d.set(apparence.rawValue, forKey: "apparence") } }
    var notation: StyleNotation { didSet { d.set(notation.rawValue, forKey: "notation") } }
    var sons: Bool { didSet { d.set(sons, forKey: "sons") } }
    var vibrations: Bool { didSet { d.set(vibrations, forKey: "vibrations") } }
    var coupsLegaux: Bool { didSet { d.set(coupsLegaux, forKey: "coupsLegaux") } }
    var coordonnees: Bool { didSet { d.set(coordonnees, forKey: "coordonnees") } }

    /// Import de parties publiques ; aucune requête réseau tant que c'est désactivé.
    var enLigne: Bool { didSet { d.set(enLigne, forKey: "enLigne") } }

    init(_ d: UserDefaults = .standard) {
        self.d = d
        func lire<T: RawRepresentable>(_ k: String, _ defaut: T) -> T where T.RawValue == String {
            d.string(forKey: k).flatMap(T.init(rawValue:)) ?? defaut
        }
        func lire(_ k: String, _ defaut: Bool) -> Bool { d.object(forKey: k) as? Bool ?? defaut }
        themeEchiquier = lire("themeEchiquier", .lagon)
        jeuPieces = lire("jeuPieces", .rhosgfx)
        apparence = lire("apparence", .systeme)
        notation = lire("notation", .francaise)
        sons = lire("sons", true)
        vibrations = lire("vibrations", true)
        coupsLegaux = lire("coupsLegaux", true)
        coordonnees = lire("coordonnees", true)
        enLigne = lire("enLigne", false)
    }
}
