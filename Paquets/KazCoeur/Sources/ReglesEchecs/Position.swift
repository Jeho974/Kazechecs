import Foundation

public enum ErreurFEN: Error, LocalizedError, Equatable {
    case champsManquants, placementInvalide, traitInvalide, roqueInvalide, enPassantInvalide, compteurInvalide
    case nombreDeRois, pionMalPlace, roiAdverseEnEchec

    public var errorDescription: String? {
        switch self {
        case .champsManquants: "La FEN est incomplète."
        case .placementInvalide: "Le placement des pièces est invalide."
        case .traitInvalide: "Le camp au trait doit être « w » ou « b »."
        case .roqueInvalide: "Les droits de roque sont invalides."
        case .enPassantInvalide: "La case de prise en passant est invalide."
        case .compteurInvalide: "Un compteur de coups est invalide."
        case .nombreDeRois: "Il faut exactement un roi de chaque couleur."
        case .pionMalPlace: "Un pion ne peut pas se trouver sur la première ou la huitième rangée."
        case .roiAdverseEnEchec: "Le camp qui n'a pas le trait est en échec : position impossible."
        }
    }
}

/// Position d'échecs complète, en valeur, immuable du point de vue de l'appelant.
public struct Position: Sendable, Hashable {
    // Un masque de 64 bits par type de pièce, et un par couleur.
    @usableFromInline var types: SIMD8<UInt64> = .zero
    @usableFromInline var couleurs: SIMD2<UInt64> = .zero
    public private(set) var trait: Couleur = .blanc
    public private(set) var roques: DroitsRoque = []
    /// Case de prise en passant telle qu'écrite en FEN (derrière le pion venant d'avancer de deux cases).
    public private(set) var enPassant: Case?
    public private(set) var demiCoups: Int = 0
    public private(set) var numeroCoup: Int = 1

    public static let fenInitiale = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    public static let initiale = try! Position(fen: fenInitiale)

    /// Échiquier vide (utile à l'éditeur).
    public init() {}

    // MARK: Lecture

    @inlinable public func masque(_ t: TypePiece, _ c: Couleur) -> UInt64 {
        types[Int(t.rawValue)] & couleurs[Int(c.rawValue)]
    }
    @inlinable public func masque(_ t: TypePiece) -> UInt64 { types[Int(t.rawValue)] }
    @inlinable public func masque(_ c: Couleur) -> UInt64 { couleurs[Int(c.rawValue)] }
    @inlinable public var occupation: UInt64 { couleurs[0] | couleurs[1] }

    public func type(sur c: Case) -> TypePiece? {
        let b = c.bit
        guard occupation & b != 0 else { return nil }
        for t in 0..<6 where types[t] & b != 0 { return TypePiece(rawValue: UInt8(t)) }
        return nil
    }
    public subscript(_ c: Case) -> Piece? {
        get {
            guard let t = type(sur: c) else { return nil }
            return Piece(t, couleurs[0] & c.bit != 0 ? .blanc : .noir)
        }
        set {
            retirer(c)
            if let p = newValue { poser(p.type, p.couleur, c) }
        }
    }
    public var pieces: [(Case, Piece)] { Cases64(occupation).map { ($0, self[$0]!) } }

    public func roi(_ c: Couleur) -> Case? {
        let r = masque(.roi, c)
        return r == 0 ? nil : Case(r.trailingZeroBitCount)
    }
    public func nombre(_ t: TypePiece, _ c: Couleur) -> Int { masque(t, c).nonzeroBitCount }
    /// Matériel en points usuels (1, 3, 3, 5, 9).
    public func materiel(_ c: Couleur) -> Int {
        TypePiece.allCases.reduce(0) { $0 + $1.valeur * nombre($1, c) }
    }

    // MARK: Modification

    @inline(__always) mutating func poser(_ t: TypePiece, _ c: Couleur, _ k: Case) {
        types[Int(t.rawValue)] |= k.bit
        couleurs[Int(c.rawValue)] |= k.bit
    }
    @inline(__always) mutating func retirer(_ k: Case) {
        let m = ~k.bit
        types &= SIMD8(repeating: m)
        couleurs &= SIMD2(repeating: m)
    }
    public mutating func definirTrait(_ c: Couleur) { trait = c; enPassant = nil }
    public mutating func definirRoques(_ r: DroitsRoque) { roques = r; nettoyerRoques() }

    /// Retire les droits de roque incompatibles avec la place du roi et des tours.
    mutating func nettoyerRoques() {
        func a(_ t: TypePiece, _ c: Couleur, _ n: Int) -> Bool { masque(t, c) & (1 << UInt64(n)) != 0 }
        if !a(.roi, .blanc, 4) { roques.subtract([.petitBlanc, .grandBlanc]) }
        if !a(.roi, .noir, 60) { roques.subtract([.petitNoir, .grandNoir]) }
        if !a(.tour, .blanc, 7) { roques.remove(.petitBlanc) }
        if !a(.tour, .blanc, 0) { roques.remove(.grandBlanc) }
        if !a(.tour, .noir, 63) { roques.remove(.petitNoir) }
        if !a(.tour, .noir, 56) { roques.remove(.grandNoir) }
    }

    // MARK: FEN

    public init(fen: String, verifier: Bool = true) throws {
        let f = fen.split(whereSeparator: \.isWhitespace).map(String.init)
        guard f.count >= 1, !f[0].isEmpty else { throw ErreurFEN.champsManquants }
        let rangees = f[0].split(separator: "/", omittingEmptySubsequences: false)
        guard rangees.count == 8 else { throw ErreurFEN.placementInvalide }
        for (i, r) in rangees.enumerated() {
            var col = 0
            for ch in r {
                if let n = ch.wholeNumberValue, ch.isASCII {
                    guard (1...8).contains(n) else { throw ErreurFEN.placementInvalide }
                    col += n
                } else {
                    guard let p = Piece(lettreFEN: ch), col < 8 else { throw ErreurFEN.placementInvalide }
                    poser(p.type, p.couleur, Case(colonne: col, rangee: 7 - i))
                    col += 1
                }
            }
            guard col == 8 else { throw ErreurFEN.placementInvalide }
        }
        if f.count > 1 {
            switch f[1] {
            case "w": trait = .blanc
            case "b": trait = .noir
            default: throw ErreurFEN.traitInvalide
            }
        }
        if f.count > 2, f[2] != "-" {
            for ch in f[2] {
                switch ch {
                case "K": roques.insert(.petitBlanc)
                case "Q": roques.insert(.grandBlanc)
                case "k": roques.insert(.petitNoir)
                case "q": roques.insert(.grandNoir)
                default: throw ErreurFEN.roqueInvalide
                }
            }
            nettoyerRoques()
        }
        if f.count > 3, f[3] != "-" {
            guard let c = Case(f[3]), c.rangee == (trait == .blanc ? 5 : 2) else { throw ErreurFEN.enPassantInvalide }
            let pion = Case(trait == .blanc ? c.index - 8 : c.index + 8)
            // Une case sans pion à prendre est ignorée plutôt que de permettre un coup impossible.
            if masque(.pion, trait.adverse) & pion.bit != 0, occupation & c.bit == 0 { enPassant = c }
        }
        if f.count > 4 {
            guard let n = Int(f[4]), n >= 0 else { throw ErreurFEN.compteurInvalide }
            demiCoups = n
        }
        if f.count > 5 {
            guard let n = Int(f[5]), n >= 0 else { throw ErreurFEN.compteurInvalide }
            numeroCoup = max(1, n)
        }
        if verifier { try valider() }
    }

    /// Vérifie que la position peut être jouée par les moteurs.
    public func valider() throws {
        guard nombre(.roi, .blanc) == 1, nombre(.roi, .noir) == 1 else { throw ErreurFEN.nombreDeRois }
        guard masque(.pion) & 0xFF00_0000_0000_00FF == 0 else { throw ErreurFEN.pionMalPlace }
        guard !estEnEchec(trait.adverse) else { throw ErreurFEN.roiAdverseEnEchec }
    }

    public var placementFEN: String {
        var s = ""
        for r in stride(from: 7, through: 0, by: -1) {
            var vide = 0
            for c in 0..<8 {
                if let p = self[Case(colonne: c, rangee: r)] {
                    if vide > 0 { s += String(vide); vide = 0 }
                    s.append(p.lettreFEN)
                } else { vide += 1 }
            }
            if vide > 0 { s += String(vide) }
            if r > 0 { s += "/" }
        }
        return s
    }
    public var fen: String {
        var r = ""
        if roques.contains(.petitBlanc) { r += "K" }
        if roques.contains(.grandBlanc) { r += "Q" }
        if roques.contains(.petitNoir) { r += "k" }
        if roques.contains(.grandNoir) { r += "q" }
        if r.isEmpty { r = "-" }
        return "\(placementFEN) \(trait == .blanc ? "w" : "b") \(r) \(enPassant?.nom ?? "-") \(demiCoups) \(numeroCoup)"
    }

    /// Clé d'identité au sens de la règle de répétition : placement, trait, roques et prise en passant réellement possible.
    public struct Cle: Hashable, Sendable {
        let types: SIMD8<UInt64>, couleurs: SIMD2<UInt64>, trait: Couleur, roques: DroitsRoque, enPassant: Case?
    }
    public var cle: Cle {
        var ep: Case?
        if let e = enPassant, coupsLegaux().contains(where: { $0.arrivee == e && type(sur: $0.depart) == .pion }) { ep = e }
        return Cle(types: types, couleurs: couleurs, trait: trait, roques: roques, enPassant: ep)
    }

    // MARK: Attaques

    /// Pièces de la couleur donnée qui attaquent la case.
    public func attaquants(de k: Case, par c: Couleur, occupation occ: UInt64) -> UInt64 {
        let cc = couleurs[Int(c.rawValue)]
        let dames = types[4]
        var a = Attaques.cavalier(k) & types[1]
        a |= Attaques.roi(k) & types[5]
        a |= Attaques.pion(k, c.adverse) & types[0]
        a |= Attaques.fou(k, occ) & (types[2] | dames)
        a |= Attaques.tour(k, occ) & (types[3] | dames)
        return a & cc
    }
    public func attaquants(de k: Case, par c: Couleur) -> UInt64 { attaquants(de: k, par: c, occupation: occupation) }
    public func estAttaquee(_ k: Case, par c: Couleur) -> Bool { attaquants(de: k, par: c) != 0 }
    public func estEnEchec(_ c: Couleur) -> Bool {
        guard let r = roi(c) else { return false }
        return estAttaquee(r, par: c.adverse)
    }
    public var echec: Bool { estEnEchec(trait) }

    // MARK: Génération des coups

    @inline(__always) private func pseudoCoups(_ ajouter: (Coup) -> Void) {
        let moi = couleurs[Int(trait.rawValue)], lui = couleurs[Int(trait.adverse.rawValue)], occ = moi | lui
        let blanc = trait == .blanc
        // Pions
        for d in Cases64(types[0] & moi) {
            let derniere = blanc ? 6 : 1, depart = blanc ? 1 : 6
            var cibles: UInt64 = 0
            let un = Case(blanc ? d.index + 8 : d.index - 8)
            if occ & un.bit == 0 {
                cibles |= un.bit
                if d.rangee == depart {
                    let deux = Case(blanc ? d.index + 16 : d.index - 16)
                    if occ & deux.bit == 0 { cibles |= deux.bit }
                }
            }
            cibles |= Attaques.pion(d, trait) & (lui | (enPassant?.bit ?? 0))
            if d.rangee == derniere {
                for a in Cases64(cibles) {
                    ajouter(Coup(d, a, promotion: .dame)); ajouter(Coup(d, a, promotion: .cavalier))
                    ajouter(Coup(d, a, promotion: .tour)); ajouter(Coup(d, a, promotion: .fou))
                }
            } else {
                for a in Cases64(cibles) { ajouter(Coup(d, a)) }
            }
        }
        for d in Cases64(types[1] & moi) { for a in Cases64(Attaques.cavalier(d) & ~moi) { ajouter(Coup(d, a)) } }
        for d in Cases64((types[2] | types[4]) & moi) { for a in Cases64(Attaques.fou(d, occ) & ~moi) { ajouter(Coup(d, a)) } }
        for d in Cases64((types[3] | types[4]) & moi) { for a in Cases64(Attaques.tour(d, occ) & ~moi) { ajouter(Coup(d, a)) } }
        for d in Cases64(types[5] & moi) {
            for a in Cases64(Attaques.roi(d) & ~moi) { ajouter(Coup(d, a)) }
            let base = blanc ? 0 : 56
            guard d.index == base + 4 else { continue }
            let petit: DroitsRoque = blanc ? .petitBlanc : .petitNoir
            let grand: DroitsRoque = blanc ? .grandBlanc : .grandNoir
            let adv = trait.adverse
            if roques.contains(petit), occ & (UInt64(0b0110_0000) << UInt64(base)) == 0,
               !estAttaquee(d, par: adv), !estAttaquee(Case(base + 5), par: adv) { ajouter(Coup(d, Case(base + 6))) }
            if roques.contains(grand), occ & (UInt64(0b0000_1110) << UInt64(base)) == 0,
               !estAttaquee(d, par: adv), !estAttaquee(Case(base + 3), par: adv) { ajouter(Coup(d, Case(base + 2))) }
        }
    }

    @inline(__always) private func laisseRoiSauf(_ c: Coup) -> Bool {
        var p = self
        p.deplacer(c)
        return !p.estEnEchec(trait)
    }

    public func coupsLegaux() -> [Coup] {
        var l: [Coup] = []
        l.reserveCapacity(48)
        pseudoCoups { if laisseRoiSauf($0) { l.append($0) } }
        return l
    }
    public func coupsLegaux(depuis d: Case) -> [Coup] { coupsLegaux().filter { $0.depart == d } }
    public func estLegal(_ c: Coup) -> Bool { coupsLegaux().contains(c) }

    // MARK: Jouer

    @inline(__always) private mutating func deplacer(_ c: Coup) {
        let couleur = trait
        guard let t = type(sur: c.depart) else { return }
        if t == .pion, c.arrivee == enPassant, c.depart.colonne != c.arrivee.colonne {
            retirer(Case(couleur == .blanc ? c.arrivee.index - 8 : c.arrivee.index + 8))
        }
        retirer(c.depart)
        if occupation & c.arrivee.bit != 0 { retirer(c.arrivee) }
        poser(c.promotion ?? t, couleur, c.arrivee)
        if t == .roi, abs(c.arrivee.colonne - c.depart.colonne) == 2 {
            let base = c.depart.index - 4
            if c.arrivee.colonne == 6 { retirer(Case(base + 7)); poser(.tour, couleur, Case(base + 5)) }
            else { retirer(Case(base)); poser(.tour, couleur, Case(base + 3)) }
        }
    }

    private static let masquesRoque: [UInt8] = {
        var m = [UInt8](repeating: 15, count: 64)
        m[0] = 15 & ~2; m[7] = 15 & ~1; m[4] = 15 & ~3
        m[56] = 15 & ~8; m[63] = 15 & ~4; m[60] = 15 & ~12
        return m
    }()

    /// Applique un coup supposé légal et renvoie la position suivante.
    public func apres(_ c: Coup) -> Position {
        var p = self
        let t = type(sur: c.depart)
        let prise = occupation & c.arrivee.bit != 0
        p.deplacer(c)
        p.enPassant = nil
        if t == .pion, abs(c.arrivee.rangee - c.depart.rangee) == 2 {
            p.enPassant = Case((c.arrivee.index + c.depart.index) / 2)
        }
        p.roques.rawValue &= Self.masquesRoque[c.depart.index] & Self.masquesRoque[c.arrivee.index]
        p.demiCoups = (t == .pion || prise) ? 0 : demiCoups + 1
        if trait == .noir { p.numeroCoup += 1 }
        p.trait = trait.adverse
        return p
    }
    /// Applique un coup s'il est légal.
    public func jouer(_ c: Coup) -> Position? { estLegal(c) ? apres(c) : nil }

    /// Position identique avec le trait à l'adversaire (analyse des menaces). `nil` si le camp au trait est en échec.
    public func passer() -> Position? {
        guard !echec else { return nil }
        var p = self
        p.trait = trait.adverse
        p.enPassant = nil
        return p
    }

    /// Pièce prise par ce coup, prise en passant comprise.
    public func pieceCapturee(par c: Coup) -> Piece? {
        if let p = self[c.arrivee] { return p.couleur == trait ? nil : p }
        if c.arrivee == enPassant, type(sur: c.depart) == .pion, c.depart.colonne != c.arrivee.colonne {
            return Piece(.pion, trait.adverse)
        }
        return nil
    }
    public func estRoque(_ c: Coup) -> Bool {
        type(sur: c.depart) == .roi && abs(c.arrivee.colonne - c.depart.colonne) == 2
    }
    /// Le coup demande-t-il un choix de promotion ?
    public func demandePromotion(_ d: Case, _ a: Case) -> Bool {
        type(sur: d) == .pion && (a.rangee == 0 || a.rangee == 7)
    }

    // MARK: Fin de partie

    public var estMat: Bool { echec && coupsLegaux().isEmpty }
    public var estPat: Bool { !echec && coupsLegaux().isEmpty }

    /// Aucun des deux camps ne peut mater : R-R, R+pièce mineure-R, ou fous tous de la même couleur de case.
    public var materielInsuffisant: Bool {
        if types[0] | types[3] | types[4] != 0 { return false }
        let mineures = (types[1] | types[2]).nonzeroBitCount
        if mineures <= 1 { return true }
        if types[1] != 0 { return false }
        let claires: UInt64 = 0x55AA_55AA_55AA_55AA
        return types[2] & claires == 0 || types[2] & ~claires == 0
    }
    /// Rois et pions seuls, chaque pion arrêté par un autre, et aucun roi ne peut atteindre un pion à prendre : plus aucun mat n'est possible.
    /// Les autres positions mortes, bien plus rares, relèvent de la règle des 75 coups.
    public var positionBloquee: Bool {
        let pions = masque(.pion)
        guard pions != 0, types[1] | types[2] | types[3] | types[4] == 0, enPassant == nil else { return false }
        guard (masque(.pion, .blanc) << 8) & ~pions == 0, (masque(.pion, .noir) >> 8) & ~pions == 0 else { return false }
        func gardees(_ c: Couleur) -> UInt64 { Cases64(masque(.pion, c)).reduce(0) { $0 | Attaques.pion($1, c) } }
        for c in Couleur.allCases {
            let defense = gardees(c.adverse)
            // Un pion peut déjà prendre.
            if defense & masque(.pion, c) != 0 { return false }
            // Cases que le roi peut atteindre, même en ignorant le roi adverse.
            var region = masque(.roi, c), bord = region
            while bord != 0 {
                let voisines = Cases64(bord).reduce(0) { $0 | Attaques.roi($1) } & ~defense
                if voisines & masque(.pion, c.adverse) != 0 { return false }
                bord = voisines & ~pions & ~region
                region |= bord
            }
        }
        return true
    }
    /// Ce camp a-t-il encore de quoi mater par une suite de coups légaux quelconque (chute au temps) ?
    public func peutMater(_ c: Couleur) -> Bool {
        if masque(.pion, c) | masque(.tour, c) | masque(.dame, c) != 0 { return true }
        let n = nombre(.cavalier, c), f = nombre(.fou, c)
        if n + f == 0 { return false }
        if n + f >= 2 { return !materielInsuffisant }
        // Une seule pièce mineure : il faut une pièce adverse qui bloque son propre roi.
        let adv = c.adverse
        if n == 1 { return masque(adv) & ~masque(.roi, adv) & ~masque(.dame, adv) != 0 }
        return masque(.pion, adv) | masque(.cavalier, adv) != 0 || (masque(.fou, adv) != 0 && !materielInsuffisant)
    }

    // MARK: Perft

    public func perft(_ profondeur: Int) -> Int {
        if profondeur == 0 { return 1 }
        let l = coupsLegaux()
        if profondeur == 1 { return l.count }
        return l.reduce(0) { $0 + apres($1).perft(profondeur - 1) }
    }

    // MARK: Symétrie

    /// Position miroir : couleurs échangées et échiquier retourné verticalement.
    public var miroir: Position {
        var p = Position()
        for (k, pc) in pieces { p.poser(pc.type, pc.couleur.adverse, Case(k.index ^ 56)) }
        p.trait = trait.adverse
        p.roques = DroitsRoque(rawValue: (roques.rawValue >> 2) | ((roques.rawValue & 3) << 2))
        p.enPassant = enPassant.map { Case($0.index ^ 56) }
        p.demiCoups = demiCoups
        p.numeroCoup = numeroCoup
        return p
    }
}

extension Position: Codable {
    public init(from decoder: Decoder) throws {
        try self.init(fen: decoder.singleValueContainer().decode(String.self), verifier: false)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(fen)
    }
}
