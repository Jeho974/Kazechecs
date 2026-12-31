import ReglesEchecs

/// Ce que l'adversaire ferait s'il jouait maintenant : mat en un coup, ou gain de matériel vérifié par les échanges.
public struct Menace: Sendable, Hashable, Identifiable {
    public enum Nature: Sendable, Hashable { case mat, gain(Int) }
    public var coup: Coup
    public var nature: Nature
    public var texte: String
    public var id: Coup { coup }

    /// Menaces contre le camp `c`, la plus grave d'abord. `nil` si la question ne se pose pas : il est en échec et doit d'abord y répondre.
    public static func contre(_ c: Couleur, dans p: Position, max n: Int = 3) -> [Menace]? {
        let q: Position
        if p.trait == c.adverse { q = p } else if let r = p.passer() { q = r } else { return nil }
        let mats = q.coupsLegaux().filter { q.apres($0).estMat }.prefix(1).map { Menace(coup: $0, nature: .mat, texte: "Mat en un coup : \(Notation.san($0, dans: q)).") }
        let gains = Echanges.enPrise(c, dans: q).compactMap { e -> Menace? in
            guard let m = Echanges.meilleurePrise(de: e.case, dans: q), !mats.contains(where: { $0.coup == m.coup }) else { return nil }
            return Menace(coup: m.coup, nature: .gain(m.gain), texte: "\(Phrase.majuscule(Phrase.piece(q, e.case))) peut être \(e.piece.type.estFeminin ? "prise" : "pris").")
        }
        return Array((mats + gains).prefix(n))
    }
}
