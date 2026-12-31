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

/// Pendule à deux temps. L'instant courant est fourni en secondes d'une horloge monotone : changer l'heure de l'iPhone n'y fait rien.
public struct Pendule: Sendable, Codable, Hashable {
    public private(set) var cadence: Cadence
    private var restants: [Double]
    public private(set) var actif: Couleur?
    private var depuis: Double?
    /// Temps restants avant chaque coup joué, pour les reprises et le temps passé par coup.
    public private(set) var historique: [[Double]] = []

    private static let origine = ContinuousClock.now
    /// Secondes écoulées sur l'horloge monotone du processus.
    public static var maintenant: Double { (ContinuousClock.now - origine) / .seconds(1) }

    public init(_ c: Cadence) { cadence = c; restants = [Double(c.secondes), Double(c.secondes)] }

    public func restant(_ c: Couleur, a t: Double = maintenant) -> Double {
        var r = restants[Int(c.rawValue)]
        if actif == c, let depuis { r -= max(0, t - depuis) }
        return max(0, r)
    }
    public mutating func demarrer(_ c: Couleur, a t: Double = maintenant) { suspendre(a: t); actif = c; depuis = t }
    /// Arrête le décompte.
    public mutating func suspendre(a t: Double = maintenant) {
        if let a = actif { restants[Int(a.rawValue)] = restant(a, a: t) }
        depuis = nil; actif = nil
    }
    /// Le camp `c` joue à l'instant `t` : incrément, puis au tour de l'autre.
    /// Renvoie `false`, sans incrément ni changement de camp, si son temps était déjà écoulé.
    @discardableResult public mutating func coupJoue(par c: Couleur, a t: Double = maintenant) -> Bool {
        guard restant(c, a: t) > 0 else {
            suspendre(a: t)
            restants[Int(c.rawValue)] = 0; actif = c
            return false
        }
        suspendre(a: t)
        historique.append(restants)
        restants[Int(c.rawValue)] += Double(cadence.increment)
        actif = c.adverse; depuis = t
        return true
    }
    /// Annule les `n` derniers coups, pendule arrêtée : l'incrément est retiré, la réflexion déjà faite reste décomptée.
    public mutating func annuler(_ n: Int, a t: Double = maintenant) {
        suspendre(a: t)
        guard n > 0 else { return }
        if historique.count >= n { restants = historique[historique.count - n] }
        historique.removeLast(min(n, historique.count))
    }
    public func tombee(a t: Double = maintenant) -> Couleur? {
        guard let a = actif, restant(a, a: t) <= 0 else { return nil }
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

    // Une pendule relue est toujours arrêtée : l'instant de départ n'a de sens que dans le processus qui l'a créé.
    private enum Cles: String, CodingKey { case cadence, restants, historique }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Cles.self)
        cadence = try c.decode(Cadence.self, forKey: .cadence)
        restants = try c.decode([Double].self, forKey: .restants)
        historique = try c.decodeIfPresent([[Double]].self, forKey: .historique) ?? []
        guard restants.count == 2, historique.allSatisfy({ $0.count == 2 }), (restants + historique.flatMap(\.self)).allSatisfy({ $0.isFinite && $0 >= 0 }) else {
            throw DecodingError.dataCorruptedError(forKey: .restants, in: c, debugDescription: "temps invalides")
        }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Cles.self)
        var p = self
        p.suspendre()
        try c.encode(p.cadence, forKey: .cadence)
        try c.encode(p.restants, forKey: .restants)
        try c.encode(p.historique, forKey: .historique)
    }
}
