import Foundation

public enum StyleNotation: String, Sendable, Codable, CaseIterable {
    case francaise, internationale
    public func lettre(_ t: TypePiece) -> String { self == .francaise ? t.lettreFrancaise : t.lettreInternationale }
    func type(_ c: Character) -> TypePiece? {
        TypePiece.allCases.first { $0 != .pion && lettre($0) == String(c) }
    }
}

public enum Notation {
    /// Notation algébrique abrégée du coup (« Cf3 », « exd5 », « O-O », « e8=D# »).
    public static func san(_ c: Coup, dans p: Position, style: StyleNotation = .francaise) -> String {
        guard let t = p.type(sur: c.depart) else { return c.uci }
        var s = ""
        if p.estRoque(c) {
            s = c.arrivee.colonne == 6 ? "O-O" : "O-O-O"
        } else {
            let prise = p.pieceCapturee(par: c) != nil
            if t == .pion {
                if prise { s += c.depart.lettreColonne + "x" }
                s += c.arrivee.nom
                if let pr = c.promotion { s += "=" + style.lettre(pr) }
            } else {
                s += style.lettre(t)
                let autres = p.coupsLegaux().filter { $0.arrivee == c.arrivee && $0.depart != c.depart && p.type(sur: $0.depart) == t }
                if !autres.isEmpty {
                    if !autres.contains(where: { $0.depart.colonne == c.depart.colonne }) { s += c.depart.lettreColonne }
                    else if !autres.contains(where: { $0.depart.rangee == c.depart.rangee }) { s += String(c.depart.rangee + 1) }
                    else { s += c.depart.nom }
                }
                if prise { s += "x" }
                s += c.arrivee.nom
            }
        }
        let q = p.apres(c)
        if q.echec { s += q.coupsLegaux().isEmpty ? "#" : "+" }
        return s
    }

    private static let figurines: [Character: TypePiece] = ["♔": .roi, "♚": .roi, "♕": .dame, "♛": .dame, "♖": .tour, "♜": .tour, "♗": .fou, "♝": .fou, "♘": .cavalier, "♞": .cavalier]

    /// Lit un coup en notation algébrique ; tolère les suffixes (!, ?, +, #) et l'absence de « = ».
    public static func lire(_ texte: some StringProtocol, dans p: Position, style: StyleNotation = .francaise) -> Coup? {
        var s = String(String(texte).compactMap { figurines[$0].map { Character(style.lettre($0)) } ?? ($0 == "♙" || $0 == "♟" ? nil : $0) })
        s.removeAll { "+#!?=".contains($0) }
        if s.hasSuffix("e.p.") { s.removeLast(4) }
        let legaux = p.coupsLegaux()
        let r = s.replacingOccurrences(of: "0", with: "O")
        if r == "O-O" || r == "O-O-O" {
            return legaux.first { p.estRoque($0) && $0.arrivee.colonne == (r == "O-O" ? 6 : 2) }
        }
        var promo: TypePiece?
        if let d = s.last, let t = style.type(d), s.count > 2 { promo = t; s.removeLast() }
        var type = TypePiece.pion
        if let premier = s.first, let t = style.type(premier) { type = t; s.removeFirst() }
        s = s.filter { $0 != "x" && $0 != ":" && $0 != "-" }
        guard s.count >= 2, let arrivee = Case(String(s.suffix(2))) else { return nil }
        var colonne: Int?, rangee: Int?
        for ch in s.dropLast(2) {
            guard let v = ch.asciiValue else { return nil }
            if (97...104).contains(v) { colonne = Int(v) - 97 }
            else if (49...56).contains(v) { rangee = Int(v) - 49 }
            else { return nil }
        }
        let l = legaux.filter {
            $0.arrivee == arrivee && $0.promotion == promo && p.type(sur: $0.depart) == type
                && (colonne == nil || $0.depart.colonne == colonne) && (rangee == nil || $0.depart.rangee == rangee)
        }
        return l.count == 1 ? l[0] : nil
    }

    /// Suite de coups numérotée : « 1. e4 e5 2. Cf3 ».
    public static func suite(_ coups: [Coup], depuis depart: Position, style: StyleNotation = .francaise, max: Int = .max) -> String {
        var p = depart, mots: [String] = []
        for (i, c) in coups.prefix(max).enumerated() {
            guard p.estLegal(c) else { break }
            let s = san(c, dans: p, style: style)
            if p.trait == .blanc { mots.append("\(p.numeroCoup). \(s)") }
            else if i == 0 { mots.append("\(p.numeroCoup)… \(s)") }
            else { mots.append(s) }
            p = p.apres(c)
        }
        // Trait d'union insécable : « O-O » n'est jamais coupé en fin de ligne.
        return mots.joined(separator: " ").replacing("-", with: "\u{2011}")
    }

    /// Lecture à voix haute : « cavalier f3 », « pion prend d5, échec ».
    public static func vocal(_ c: Coup, dans p: Position) -> String {
        guard let t = p.type(sur: c.depart) else { return c.uci }
        var s: String
        if p.estRoque(c) { s = c.arrivee.colonne == 6 ? "petit roque" : "grand roque" }
        else {
            s = t.nom
            if let k = p.pieceCapturee(par: c) { s += " \(c.depart.nom) prend \(k.type.nom) \(c.arrivee.nom)" }
            else { s += " \(c.depart.nom) \(c.arrivee.nom)" }
            if let pr = c.promotion { s += ", promotion en \(pr.nom)" }
        }
        let q = p.apres(c)
        if q.echec { s += q.coupsLegaux().isEmpty ? ", échec et mat" : ", échec" }
        return s
    }
}
