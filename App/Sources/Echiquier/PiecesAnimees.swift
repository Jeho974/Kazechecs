import ReglesEchecs

/// Pièce affichée, suivie d'une position à l'autre pour animer les déplacements.
struct PieceAffichee: Identifiable, Equatable {
    let id: Int
    var piece: Piece
    var place: Case
}

/// Associe les pièces de deux positions successives, quel que soit le sens de navigation.
struct SuiviPieces: Equatable {
    private(set) var pieces: [PieceAffichee] = []
    private var prochain = 0

    init(_ p: Position) { mettreAJour(p) }

    mutating func mettreAJour(_ p: Position) {
        var restantes: [PieceAffichee] = [], orphelines: [PieceAffichee] = []
        var aPlacer = Dictionary(uniqueKeysWithValues: p.pieces.map { ($0.0, $0.1) })
        for a in pieces {
            if aPlacer[a.place] == a.piece { restantes.append(a); aPlacer[a.place] = nil } else { orphelines.append(a) }
        }
        // D'abord les déplacements simples, puis les promotions (ou leur annulation).
        for exact in [true, false] {
            for (c, q) in aPlacer.sorted(by: { $0.key < $1.key }) {
                let candidats = orphelines.indices.filter { i in
                    let o = orphelines[i].piece
                    return exact ? o == q : o.couleur == q.couleur && (o.type == .pion || q.type == .pion)
                }
                guard let i = candidats.min(by: { distance(orphelines[$0].place, c) < distance(orphelines[$1].place, c) }) else { continue }
                var o = orphelines.remove(at: i)
                o.place = c; o.piece = q
                restantes.append(o); aPlacer[c] = nil
            }
        }
        for (c, q) in aPlacer.sorted(by: { $0.key < $1.key }) {
            restantes.append(PieceAffichee(id: prochain, piece: q, place: c)); prochain += 1
        }
        pieces = restantes.sorted { $0.id < $1.id }
    }
    private func distance(_ a: Case, _ b: Case) -> Int { max(abs(a.colonne - b.colonne), abs(a.rangee - b.rangee)) }
}
