import Foundation

/// Cadence d'une partie : temps initial et incrément, en secondes. `nil` partout où la partie est sans limite.
public struct Cadence: Sendable, Codable, Hashable, Identifiable {
    public var secondes: Int
    public var increment: Int
    public init(secondes: Int, increment: Int = 0) { self.secondes = secondes; self.increment = increment }
    public init(minutes: Int, increment: Int = 0) { self.init(secondes: minutes * 60, increment: increment) }
    public var id: String { texte }

    public enum Categorie: String, Sendable, Codable, CaseIterable {
        case bullet, blitz, rapide, classique, sansLimite
        public var nom: String {
            switch self {
            case .bullet: "Bullet"
            case .blitz: "Blitz"
            case .rapide: "Rapide"
            case .classique: "Classique"
            case .sansLimite: "Sans limite"
            }
        }
    }
    /// Durée estimée pour 40 coups, comme sur la plupart des serveurs.
    public var categorie: Categorie {
        switch secondes + 40 * increment {
        case ..<180: .bullet
        case ..<480: .blitz
        case ..<1500: .rapide
        default: .classique
        }
    }
    public var texte: String {
        let base = secondes % 60 == 0 ? "\(secondes / 60)" : secondes < 60 ? "\(secondes) s" : "\(secondes / 60):\(String(format: "%02d", secondes % 60))"
        return "\(base) + \(increment)"
    }
    public static let proposees: [Cadence] = [
        .init(minutes: 1), .init(minutes: 2, increment: 1), .init(minutes: 3), .init(minutes: 3, increment: 2), .init(minutes: 5), .init(minutes: 5, increment: 3),
        .init(minutes: 10), .init(minutes: 15, increment: 10), .init(minutes: 30), .init(minutes: 30, increment: 20),
    ]
}

/// Pendule à deux temps. L'instant courant est toujours fourni par l'appelant, ce qui la rend testable.
public struct Pendule: Sendable, Codable, Hashable {
    public private(set) var cadence: Cadence
    private var restants: [Double]
    public private(set) var actif: Couleur?
    private var depuis: Date?

    public init(_ c: Cadence) { cadence = c; restants = [Double(c.secondes), Double(c.secondes)] }

    public func restant(_ c: Couleur, a d: Date = .now) -> Double {
        var r = restants[Int(c.rawValue)]
        if actif == c, let depuis { r -= max(0, d.timeIntervalSince(depuis)) }
        return max(0, r)
    }
    public mutating func demarrer(_ c: Couleur, a d: Date = .now) { suspendre(a: d); actif = c; depuis = d }
    /// Arrête le décompte sans changer de camp.
    public mutating func suspendre(a d: Date = .now) {
        if let a = actif { restants[Int(a.rawValue)] = restant(a, a: d) }
        depuis = nil; actif = nil
    }
    /// Le camp actif vient de jouer : incrément, puis au tour de l'autre.
    public mutating func coupJoue(par c: Couleur, a d: Date = .now) {
        suspendre(a: d)
        restants[Int(c.rawValue)] += Double(cadence.increment)
        actif = c.adverse; depuis = d
    }
    public func tombee(a d: Date = .now) -> Couleur? {
        guard let a = actif, restant(a, a: d) <= 0 else { return nil }
        return a
    }
    /// « 4:32 », puis « 0:09,4 » sous vingt secondes.
    public static func texte(_ s: Double) -> String {
        if s < 20 {
            let t = Int((s * 10).rounded(.down))
            return "0:\(String(format: "%02d", t / 10)),\(t % 10)"
        }
        let n = Int(s.rounded(.up))
        return n >= 3600 ? "\(n / 3600):\(String(format: "%02d", n / 60 % 60)):\(String(format: "%02d", n % 60))" : "\(n / 60):\(String(format: "%02d", n % 60))"
    }
}
