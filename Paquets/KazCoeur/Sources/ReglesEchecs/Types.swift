import Foundation

public enum Couleur: UInt8, Sendable, Codable, Hashable, CaseIterable {
    case blanc = 0, noir = 1
    @inlinable public var adverse: Couleur { self == .blanc ? .noir : .blanc }
    public var nom: String { self == .blanc ? "Blancs" : "Noirs" }
}

public enum TypePiece: UInt8, Sendable, Codable, Hashable, CaseIterable {
    case pion = 0, cavalier, fou, tour, dame, roi

    public var nom: String {
        switch self {
        case .pion: "pion"
        case .cavalier: "cavalier"
        case .fou: "fou"
        case .tour: "tour"
        case .dame: "dame"
        case .roi: "roi"
        }
    }
    /// Article défini élidé si besoin : « la dame », « le fou ».
    public var nomAvecArticle: String { (self == .tour || self == .dame ? "la " : "le ") + nom }
    public var estFeminin: Bool { self == .tour || self == .dame }

    public var lettreFrancaise: String {
        switch self {
        case .pion: ""
        case .cavalier: "C"
        case .fou: "F"
        case .tour: "T"
        case .dame: "D"
        case .roi: "R"
        }
    }
    public var lettreInternationale: String {
        switch self {
        case .pion: ""
        case .cavalier: "N"
        case .fou: "B"
        case .tour: "R"
        case .dame: "Q"
        case .roi: "K"
        }
    }
    /// Lettre minuscule utilisée en FEN et en notation UCI.
    public var lettreFEN: Character {
        switch self {
        case .pion: "p"
        case .cavalier: "n"
        case .fou: "b"
        case .tour: "r"
        case .dame: "q"
        case .roi: "k"
        }
    }
    public init?(lettreFEN: Character) {
        switch lettreFEN.lowercased() {
        case "p": self = .pion
        case "n": self = .cavalier
        case "b": self = .fou
        case "r": self = .tour
        case "q": self = .dame
        case "k": self = .roi
        default: return nil
        }
    }
    /// Valeur pédagogique usuelle, en pions.
    public var valeur: Int {
        switch self {
        case .pion: 1
        case .cavalier, .fou: 3
        case .tour: 5
        case .dame: 9
        case .roi: 0
        }
    }
}

public struct Piece: Sendable, Codable, Hashable {
    public var type: TypePiece
    public var couleur: Couleur
    @inlinable public init(_ type: TypePiece, _ couleur: Couleur) { self.type = type; self.couleur = couleur }

    public init?(lettreFEN c: Character) {
        guard let t = TypePiece(lettreFEN: c) else { return nil }
        self.init(t, c.isUppercase ? .blanc : .noir)
    }
    public var lettreFEN: Character {
        couleur == .blanc ? Character(type.lettreFEN.uppercased()) : type.lettreFEN
    }
    /// « cavalier blanc », « tour noire »…
    public var nomComplet: String {
        let adj: String
        if type.estFeminin { adj = couleur == .blanc ? "blanche" : "noire" } else { adj = couleur == .blanc ? "blanc" : "noir" }
        return "\(type.nom) \(adj)"
    }
}

/// Une case de l'échiquier : a1 = 0, b1 = 1, … h8 = 63.
public struct Case: RawRepresentable, Sendable, Codable, Hashable, Comparable, CustomStringConvertible {
    public var rawValue: UInt8
    @inlinable public init(rawValue: UInt8) { self.rawValue = rawValue }
    @inlinable public init(_ index: Int) { rawValue = UInt8(truncatingIfNeeded: index) }
    @inlinable public init(colonne: Int, rangee: Int) { self.init(rangee * 8 + colonne) }

    public init?(_ nom: some StringProtocol) {
        let u = Array(nom.utf8)
        guard u.count == 2, (97...104).contains(u[0]), (49...56).contains(u[1]) else { return nil }
        self.init(colonne: Int(u[0]) - 97, rangee: Int(u[1]) - 49)
    }

    @inlinable public var index: Int { Int(rawValue) }
    /// 0 = colonne a … 7 = colonne h.
    @inlinable public var colonne: Int { Int(rawValue & 7) }
    /// 0 = première rangée … 7 = huitième rangée.
    @inlinable public var rangee: Int { Int(rawValue >> 3) }
    @inlinable public var bit: UInt64 { 1 << UInt64(rawValue) }
    public var estClaire: Bool { (colonne + rangee) % 2 == 1 }
    public var lettreColonne: String { String(UnicodeScalar(UInt8(97 + colonne))) }
    public var nom: String { lettreColonne + String(rangee + 1) }
    public var description: String { nom }
    public static func < (a: Case, b: Case) -> Bool { a.rawValue < b.rawValue }
    public static let toutes: [Case] = (0..<64).map { Case($0) }

    public func decalee(colonnes: Int, rangees: Int) -> Case? {
        let c = colonne + colonnes, r = rangee + rangees
        guard (0..<8).contains(c), (0..<8).contains(r) else { return nil }
        return Case(colonne: c, rangee: r)
    }
}

public struct Coup: Sendable, Codable, Hashable, CustomStringConvertible {
    public var depart: Case
    public var arrivee: Case
    public var promotion: TypePiece?

    @inlinable public init(_ depart: Case, _ arrivee: Case, promotion: TypePiece? = nil) {
        self.depart = depart; self.arrivee = arrivee; self.promotion = promotion
    }

    public init?(uci: some StringProtocol) {
        let s = Array(uci)
        guard s.count == 4 || s.count == 5,
              let d = Case(String(s[0...1])), let a = Case(String(s[2...3])) else { return nil }
        var p: TypePiece?
        if s.count == 5 {
            guard let t = TypePiece(lettreFEN: s[4]), t != .pion, t != .roi else { return nil }
            p = t
        }
        self.init(d, a, promotion: p)
    }
    public var uci: String { depart.nom + arrivee.nom + (promotion.map { String($0.lettreFEN) } ?? "") }
    public var description: String { uci }
}

/// Parcourt les cases d'un ensemble représenté sur 64 bits.
public struct Cases64: Sequence, IteratorProtocol, Sendable {
    @usableFromInline var bits: UInt64
    @inlinable public init(_ bits: UInt64) { self.bits = bits }
    @inlinable public mutating func next() -> Case? {
        guard bits != 0 else { return nil }
        let i = bits.trailingZeroBitCount
        bits &= bits - 1
        return Case(i)
    }
}

public struct DroitsRoque: OptionSet, Sendable, Codable, Hashable {
    public var rawValue: UInt8
    @inlinable public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static let petitBlanc = DroitsRoque(rawValue: 1)
    public static let grandBlanc = DroitsRoque(rawValue: 2)
    public static let petitNoir = DroitsRoque(rawValue: 4)
    public static let grandNoir = DroitsRoque(rawValue: 8)
    public static let tous: DroitsRoque = [.petitBlanc, .grandBlanc, .petitNoir, .grandNoir]
}
