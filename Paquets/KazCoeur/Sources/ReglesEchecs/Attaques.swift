/// Tables et calculs d'attaques sur 64 bits.
public enum Attaques {
    static let colonneA: UInt64 = 0x0101_0101_0101_0101
    static let colonneH: UInt64 = 0x8080_8080_8080_8080

    /// Rayons : 8 directions × 64 cases. 0-3 vers les index croissants, 4-7 vers les décroissants.
    private static let directions: [(Int, Int)] = [(0, 1), (1, 0), (1, 1), (-1, 1), (0, -1), (-1, 0), (-1, -1), (1, -1)]

    nonisolated(unsafe) static let rayons: UnsafePointer<UInt64> = {
        let p = UnsafeMutablePointer<UInt64>.allocate(capacity: 512)
        for (d, (dc, dr)) in directions.enumerated() {
            for i in 0..<64 {
                var b: UInt64 = 0
                var c = Case(i).decalee(colonnes: dc, rangees: dr)
                while let k = c { b |= k.bit; c = k.decalee(colonnes: dc, rangees: dr) }
                p[d * 64 + i] = b
            }
        }
        return UnsafePointer(p)
    }()

    nonisolated(unsafe) static let sauts: UnsafePointer<UInt64> = {
        // 0..63 cavalier, 64..127 roi, 128..191 pion blanc, 192..255 pion noir
        let p = UnsafeMutablePointer<UInt64>.allocate(capacity: 256)
        let cav = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]
        let roi = [(0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1)]
        for (k, liste) in [cav, roi, [(-1, 1), (1, 1)], [(-1, -1), (1, -1)]].enumerated() {
            for i in 0..<64 {
                p[k * 64 + i] = liste.reduce(0) { $0 | (Case(i).decalee(colonnes: $1.0, rangees: $1.1)?.bit ?? 0) }
            }
        }
        return UnsafePointer(p)
    }()

    @inline(__always) static func rayon(_ d: Int, _ c: Int, _ occ: UInt64, _ r: UnsafePointer<UInt64>) -> UInt64 {
        let a = r[d * 64 + c]
        let b = a & occ
        if b == 0 { return a }
        let i = d < 4 ? b.trailingZeroBitCount : 63 - b.leadingZeroBitCount
        return a ^ r[d * 64 + i]
    }

    public static func tour(_ c: Case, _ occ: UInt64) -> UInt64 {
        let r = rayons, i = c.index
        return rayon(0, i, occ, r) | rayon(1, i, occ, r) | rayon(4, i, occ, r) | rayon(5, i, occ, r)
    }
    public static func fou(_ c: Case, _ occ: UInt64) -> UInt64 {
        let r = rayons, i = c.index
        return rayon(2, i, occ, r) | rayon(3, i, occ, r) | rayon(6, i, occ, r) | rayon(7, i, occ, r)
    }
    public static func cavalier(_ c: Case) -> UInt64 { sauts[c.index] }
    public static func roi(_ c: Case) -> UInt64 { sauts[64 + c.index] }
    /// Cases attaquées par un pion de cette couleur posé sur `c`.
    public static func pion(_ c: Case, _ couleur: Couleur) -> UInt64 { sauts[128 + Int(couleur.rawValue) * 64 + c.index] }

    public static func piece(_ t: TypePiece, _ couleur: Couleur, _ c: Case, _ occ: UInt64) -> UInt64 {
        switch t {
        case .pion: pion(c, couleur)
        case .cavalier: cavalier(c)
        case .fou: fou(c, occ)
        case .tour: tour(c, occ)
        case .dame: tour(c, occ) | fou(c, occ)
        case .roi: roi(c)
        }
    }

    /// Cases strictement comprises entre deux cases alignées (vide sinon).
    public static func entre(_ a: Case, _ b: Case) -> UInt64 {
        for d in 0..<8 where rayons[d * 64 + a.index] & b.bit != 0 {
            return rayons[d * 64 + a.index] & ~rayons[d * 64 + b.index] & ~b.bit
        }
        return 0
    }
    /// Direction (0…7) de `a` vers `b` si les cases sont alignées.
    public static func direction(_ a: Case, _ b: Case) -> Int? {
        (0..<8).first { rayons[$0 * 64 + a.index] & b.bit != 0 }
    }
    public static func rayonComplet(_ a: Case, direction d: Int) -> UInt64 { rayons[d * 64 + a.index] }
}
