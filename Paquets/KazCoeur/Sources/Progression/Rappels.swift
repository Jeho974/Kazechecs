import Foundation

public enum TypeRappel: String, Codable, CaseIterable, Sendable, Identifiable {
    case entrainement, puzzle, revisions, objectif, rapport
    public var id: String { rawValue }
}

public struct ReglageRappel: Codable, Sendable, Hashable {
    public var actif: Bool
    public var heure: Int
    public var minute: Int
    /// 1 pour lundi, jusqu'à 7 pour dimanche.
    public var jours: Set<Int>
    public init(actif: Bool = false, heure: Int, minute: Int = 0, jours: Set<Int> = Set(1...7)) { self.actif = actif; self.heure = heure; self.minute = minute; self.jours = jours }
    public static func parDefaut(_ t: TypeRappel) -> Self {
        switch t {
        case .entrainement: .init(heure: 18, minute: 30)
        case .puzzle: .init(heure: 8)
        case .revisions: .init(heure: 12, minute: 30)
        case .objectif: .init(heure: 20)
        case .rapport: .init(heure: 9, jours: [1])
        }
    }
    public var estValide: Bool { (0...23).contains(heure) && (0...59).contains(minute) && jours.isSubset(of: Set(1...7)) }
}

/// Ce que l'app sait au moment de programmer les rappels.
public struct EtatRappels: Sendable {
    public var echeances: [Date]
    public var puzzleFait: Bool
    public var objectif: Int
    public var faits: Int
    public var actifAujourdhui: Bool
    public init(echeances: [Date] = [], puzzleFait: Bool = false, objectif: Int = 5, faits: Int = 0, actifAujourdhui: Bool = false) {
        self.echeances = echeances; self.puzzleFait = puzzleFait; self.objectif = objectif; self.faits = faits; self.actifAujourdhui = actifAujourdhui
    }
}

public struct RappelPrevu: Sendable, Hashable, Identifiable {
    public var type: TypeRappel
    public var date: Date
    /// Sans fuseau : iOS sonne à l'heure locale, même après un voyage.
    public var composants: DateComponents
    /// Révisions en attente à cette date, ou exercices qui manquent pour l'objectif.
    public var nombre: Int?
    public init(type: TypeRappel, date: Date, composants: DateComponents, nombre: Int? = nil) { self.type = type; self.date = date; self.composants = composants; self.nombre = nombre }
    public var id: String { "rappel-\(type.rawValue)-\(composants.year!)-\(composants.month!)-\(composants.day!)" }
}

/// Les rappels sont datés, jamais répétés sans fin : chacun dit la vérité si l'app n'est pas ouverte d'ici là.
/// L'app les refait à chaque passage. Sans visite pendant douze jours, ils s'arrêtent d'eux-mêmes.
public enum PlanRappels {
    public static let horizon = 12
    /// iOS garde au plus 64 rappels en attente.
    public static let maximum = 60

    public static func prevoir(_ reglages: [TypeRappel: ReglageRappel], etat e: EtatRappels, maintenant: Date, calendrier c: Calendar) -> [RappelPrevu] {
        var l: [RappelPrevu] = []
        let debut = c.startOfDay(for: maintenant)
        for (t, r) in reglages where r.actif && r.estValide {
            for i in 0..<horizon {
                guard let j = c.date(byAdding: .day, value: i, to: debut), r.jours.contains((c.component(.weekday, from: j) + 5) % 7 + 1),
                      let d = c.date(bySettingHour: r.heure, minute: r.minute, second: 0, of: j), d > maintenant else { continue }
                var n: Int?
                switch t {
                case .entrainement: if i == 0, e.actifAujourdhui { continue }
                case .puzzle: if i == 0, e.puzzleFait { continue }
                case .revisions:
                    let k = e.echeances.count { $0 <= d }
                    if k == 0 { continue }
                    n = k
                case .objectif:
                    let k = e.objectif - (i == 0 ? e.faits : 0)
                    if k <= 0 { continue }
                    n = k
                case .rapport: break
                }
                l.append(RappelPrevu(type: t, date: d, composants: c.dateComponents([.year, .month, .day, .hour, .minute], from: d), nombre: n))
            }
        }
        return Array(l.sorted { ($0.date, $0.type.rawValue) < ($1.date, $1.type.rawValue) }.prefix(maximum))
    }
}
