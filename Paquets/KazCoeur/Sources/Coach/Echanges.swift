import ReglesEchecs

/// Bilan statique des échanges sur une case (« SEE »), en points de pièces.
public enum Echanges {
    static func valeur(_ t: TypePiece) -> Int {
        switch t { case .pion: 100; case .cavalier: 320; case .fou: 330; case .tour: 500; case .dame: 950; case .roi: 20_000 }
    }

    /// Gain matériel (centipions) du camp qui joue `c`, en supposant les meilleures reprises de part et d'autre sur la case d'arrivée.
    public static func gain(_ c: Coup, dans p: Position) -> Int {
        guard let piece = p.type(sur: c.depart) else { return 0 }
        var occ = p.occupation & ~c.depart.bit
        var gains = [p.pieceCapturee(par: c).map { valeur($0.type) } ?? 0]
        if p.type(sur: c.arrivee) == nil, gains[0] > 0 {   // prise en passant
            occ &= ~Case(colonne: c.arrivee.colonne, rangee: c.depart.rangee).bit
        }
        var surCase = valeur(piece)
        if let pr = c.promotion { gains[0] += valeur(pr) - valeur(.pion); surCase = valeur(pr) }
        occ |= c.arrivee.bit
        var camp = p.trait.adverse
        while true {
            let att = p.attaquants(de: c.arrivee, par: camp, occupation: occ) & occ & ~c.arrivee.bit
            guard let (k, t) = plusPetit(att, camp, p) else { break }
            // Le roi ne peut reprendre que si la case n'est plus défendue.
            if t == .roi, p.attaquants(de: c.arrivee, par: camp.adverse, occupation: occ & ~k.bit) & occ & ~c.arrivee.bit != 0 { break }
            gains.append(surCase - gains.last!)
            surCase = valeur(t)
            occ &= ~k.bit
            camp = camp.adverse
        }
        // Chaque camp peut s'arrêter de reprendre quand cela l'arrange.
        for i in stride(from: gains.count - 1, to: 0, by: -1) { gains[i - 1] = -max(-gains[i - 1], gains[i]) }
        return gains[0]
    }

    private static func plusPetit(_ masque: UInt64, _ camp: Couleur, _ p: Position) -> (Case, TypePiece)? {
        for t in TypePiece.allCases {
            let m = masque & p.masque(t, camp)
            if m != 0 { return (Case(m.trailingZeroBitCount), t) }
        }
        return nil
    }

    /// Meilleure prise légale de cette case pour le camp au trait, si elle gagne du matériel.
    public static func meilleurePrise(de k: Case, dans p: Position) -> (coup: Coup, gain: Int)? {
        p.coupsLegaux().filter { $0.arrivee == k && ($0.promotion ?? .dame) == .dame }
            .map { ($0, gain($0, dans: p)) }.filter { $0.1 > 0 }.max { $0.1 < $1.1 }.map { (coup: $0.0, gain: $0.1) }
    }

    /// Pièces du camp `c` que l'adversaire peut gagner s'il a le trait, de la plus coûteuse à la moins coûteuse.
    public static func enPrise(_ c: Couleur, dans p: Position) -> [(case: Case, piece: Piece, gain: Int)] {
        let q: Position
        if p.trait == c.adverse { q = p } else if let r = p.passer() { q = r } else { return [] }
        return Cases64(q.masque(c) & ~q.masque(.roi)).compactMap { k in
            meilleurePrise(de: k, dans: q).map { (case: k, piece: q[k]!, gain: $0.gain) }
        }.sorted { $0.gain > $1.gain }
    }
}
