import ReglesEchecs

/// Encodage des positions pour Maia-3, adapté de `maia3/dataset.py` et `maia3/utils.py` (CSSLab, AGPL-3.0).
///
/// Le réseau voit toujours l'échiquier du côté du joueur au trait : la position est retournée pour les Noirs.
/// Chaque case porte 8 plans d'historique de 12 pièces, du plus ancien au plus récent.
enum EncodageMaia {
    static let historique = 8
    static let taille = 64 * 12 * historique
    static let nombreDeCoups = 4096 + 256

    static func encoder(_ positions: [Position]) -> [Float] {
        var t = [Float](repeating: 0, count: taille)
        let recentes = Array(positions.suffix(historique))
        for h in 0..<historique {
            // Un historique court est complété par la plus ancienne position connue.
            let p = recentes[max(0, h - (historique - recentes.count))]
            let retourner = p.trait == .noir
            for (c, piece) in p.pieces {
                let k = retourner ? c.index ^ 56 : c.index
                let adverse = piece.couleur != p.trait
                t[k * 12 * historique + h * 12 + Int(piece.type.rawValue) + (adverse ? 6 : 0)] = 1
            }
        }
        return t
    }

    static func indice(_ c: Coup, trait: Couleur) -> Int {
        let x = trait == .noir ? 56 : 0
        let d = c.depart.index ^ x, a = c.arrivee.index ^ x
        guard let p = c.promotion else { return d * 64 + a }
        let k = switch p { case .dame: 0; case .tour: 1; case .fou: 2; default: 3 }
        return 4096 + (d % 8) * 32 + (a % 8) * 4 + k
    }
}
