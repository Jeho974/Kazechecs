import Foundation

/// Répétition espacée : chaque carte revient juste avant l'oubli. Inspirée de SM-2 (P. Wozniak, 1987).
public struct CarteRevision: Sendable, Codable, Hashable {
    public enum Reponse: Sendable { case oubli, hesitation, facile }
    /// Intervalle courant, en jours.
    public var intervalle: Double = 0
    public var aisance: Double = 2.5
    public var succes: Int = 0
    public var oublis: Int = 0
    public var echeance: Date

    public init(echeance: Date = .now) { self.echeance = echeance }
    public func estDue(_ d: Date = .now) -> Bool { echeance <= d }
    /// Carte considérée comme acquise au-delà de trois semaines.
    public var estAcquise: Bool { intervalle >= 21 }

    public func apres(_ r: Reponse, le d: Date = .now) -> CarteRevision {
        var c = self
        switch r {
        case .oubli:
            c.oublis += 1; c.succes = 0; c.aisance = max(1.3, aisance - 0.2)
            c.intervalle = 0
            c.echeance = d.addingTimeInterval(600)
            return c
        case .hesitation:
            c.aisance = max(1.3, aisance - 0.1)
        case .facile:
            c.aisance = min(3, aisance + 0.05)
        }
        c.succes += 1
        c.intervalle = switch c.succes {
        case 1: 1
        case 2: r == .facile ? 4 : 3
        default: min(365, max(intervalle + 1, intervalle * (r == .facile ? c.aisance : 1.4)))
        }
        c.echeance = d.addingTimeInterval(c.intervalle * 86400)
        return c
    }
}
