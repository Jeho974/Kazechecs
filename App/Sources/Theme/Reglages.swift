import Coach
import ReglesEchecs
import SwiftUI

nonisolated enum Apparence: String, CaseIterable, Codable { case systeme, clair, sombre }

nonisolated enum VitesseAnimation: String, CaseIterable, Identifiable {
    case aucune, rapide, normale, lente
    var id: String { rawValue }
    var duree: Double { switch self { case .aucune: 0; case .rapide: 0.12; case .normale: 0.2; case .lente: 0.45 } }
    var nom: LocalizedStringKey { switch self { case .aucune: "Sans animation"; case .rapide: "Rapide"; case .normale: "Normal"; case .lente: "Lent" } }
}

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

    var vitesse: VitesseAnimation { didSet { d.set(vitesse.rawValue, forKey: "vitesse") } }
    /// Commandes principales à gauche.
    var gaucher: Bool { didSet { d.set(gaucher, forKey: "gaucher") } }
    var caseClaire: UInt32 { didSet { d.set(Int(caseClaire), forKey: "caseClaire") } }
    var caseFoncee: UInt32 { didSet { d.set(Int(caseFoncee), forKey: "caseFoncee") } }

    /// Niveau des explications du coach ; `nil` tant que le joueur n'a pas choisi.
    var niveauExplication: NiveauExplication? { didSet { d.set(niveauExplication?.rawValue, forKey: "niveauExplication") } }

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
        niveauExplication = d.string(forKey: "niveauExplication").flatMap(NiveauExplication.init(rawValue:))
        vitesse = lire("vitesse", .normale)
        gaucher = lire("gaucher", false)
        caseClaire = (d.object(forKey: "caseClaire") as? Int).flatMap(UInt32.init(exactly:)) ?? 0xEDE6F2
        caseFoncee = (d.object(forKey: "caseFoncee") as? Int).flatMap(UInt32.init(exactly:)) ?? 0x8C76A8
    }
}
