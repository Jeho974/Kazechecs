import ReglesEchecs

/// Motif tactique ou stratégique reconnu avec certitude sur l'échiquier.
public enum Motif: Sendable, Hashable {
    case mat(en: Int)
    case matDuCouloir
    case pieceEnPrise(Case, Piece)
    case fourchette(attaquant: Case, cibles: [Case])
    /// `absolu` : la pièce clouée ne peut pas bouger sans exposer son roi.
    case clouage(clouee: Case, par: Case, derriere: Case, absolu: Bool)
    case enfilade(devant: Case, derriere: Case, par: Case)
    case decouverte(par: Case, cible: Case)
    case echecDouble
    case promotion(Case)
    case pionPasse(Case)
    case roiExpose(Couleur)
    case piecePiegee(Case, Piece)

    public var nom: String {
        switch self {
        case .mat: "Mat"
        case .matDuCouloir: "Mat du couloir"
        case .pieceEnPrise: "Pièce en prise"
        case .fourchette: "Fourchette"
        case .clouage: "Clouage"
        case .enfilade: "Enfilade"
        case .decouverte: "Attaque à la découverte"
        case .echecDouble: "Échec double"
        case .promotion: "Promotion"
        case .pionPasse: "Pion passé"
        case .roiExpose: "Roi exposé"
        case .piecePiegee: "Pièce enfermée"
        }
    }
    /// Identifiant du thème, commun aux leçons, aux puzzles et aux statistiques.
    public var theme: String {
        switch self {
        case .mat: "mat"
        case .matDuCouloir: "couloir"
        case .pieceEnPrise: "pieceEnPrise"
        case .fourchette: "fourchette"
        case .clouage: "clouage"
        case .enfilade: "enfilade"
        case .decouverte: "decouverte"
        case .echecDouble: "echecDouble"
        case .promotion: "promotion"
        case .pionPasse: "pionPasse"
        case .roiExpose: "roiExpose"
        case .piecePiegee: "piecePiegee"
        }
    }
}

public enum Detecteurs {
    private static func valeur(_ p: Position, _ c: Case) -> Int { p[c].map { $0.type == .roi ? 100 : $0.type.valeur } ?? 0 }

    /// Motifs créés par le coup `c`. La liste est ordonnée du plus au moins important.
    public static func apres(_ c: Coup, dans p: Position) -> [Motif] {
        let q = p.apres(c), moi = p.trait, lui = moi.adverse
        var l: [Motif] = []
        if q.estMat {
            l.append(estCouloir(q) ? .matDuCouloir : .mat(en: 1))
            return l
        }
        if let r = q.roi(lui), q.attaquants(de: r, par: moi).nonzeroBitCount >= 2 { l.append(.echecDouble) }
        if c.promotion != nil { l.append(.promotion(c.arrivee)) }
        if let f = fourchette(c.arrivee, q, moi) { l.append(f) }
        l += lignes(q, moi).filter { m in
            // Seulement les clouages et enfilades qui n'existaient pas avant le coup.
            switch m {
            case .clouage(let a, let b, _, _), .enfilade(let a, _, let b): b == c.arrivee || a == c.arrivee || !lignes(p, moi).contains(m)
            default: false
            }
        }
        if let d = decouverte(c, p, q) { l.append(d) }
        return l
    }

    /// Le mat est donné sur la dernière rangée, le roi étant bloqué par ses propres pions.
    static func estCouloir(_ q: Position) -> Bool {
        let c = q.trait
        guard let r = q.roi(c), r.rangee == (c == .blanc ? 0 : 7) else { return false }
        let donneurs = Array(Cases64(q.attaquants(de: r, par: c.adverse)))
        guard donneurs.count == 1, donneurs[0].rangee == r.rangee, [.tour, .dame].contains(q.type(sur: donneurs[0])) else { return false }
        let devant = (-1...1).compactMap { r.decalee(colonnes: $0, rangees: c == .blanc ? 1 : -1) }
        let bloquees = devant.filter { q[$0] == Piece(.pion, c) }.count
        return bloquees >= 2
    }

    /// La pièce en `k` attaque-t-elle au moins deux cibles rentables ou décisives, sans pouvoir être prise avec profit ?
    static func fourchette(_ k: Case, _ q: Position, _ moi: Couleur) -> Motif? {
        guard let a = q[k] else { return nil }
        let lui = moi.adverse
        let cibles = Cases64(Attaques.piece(a.type, moi, k, q.occupation) & q.masque(lui)).filter { x in
            guard let t = q.type(sur: x) else { return false }
            if t == .roi { return true }
            if t == .pion { return false }
            if t.valeur > a.type.valeur { return true }
            return t.valeur >= 3 && q.attaquants(de: x, par: lui) == 0
        }
        guard cibles.count >= 2 else { return nil }
        // Une fourchette que l'adversaire supprime en prenant la pièce n'en est pas une.
        if Echanges.meilleurePrise(de: k, dans: q) != nil { return nil }
        // Attaquer seulement une dame et un roi avec une dame n'est pas une fourchette gagnante.
        return .fourchette(attaquant: k, cibles: cibles.sorted { valeur(q, $0) > valeur(q, $1) })
    }

    /// Clouages et enfilades exercés par le camp `moi`.
    public static func lignes(_ q: Position, _ moi: Couleur) -> [Motif] {
        let lui = moi.adverse, occ = q.occupation
        var l: [Motif] = []
        for (t, dirs) in [(TypePiece.fou, [2, 3, 6, 7]), (.tour, [0, 1, 4, 5]), (.dame, Array(0..<8))] {
            for k in Cases64(q.masque(t, moi)) {
                for d in dirs {
                    let rayon = Attaques.rayonComplet(k, direction: d) & occ
                    let ordre = Cases64(rayon).sorted { d < 4 ? $0 < $1 : $0 > $1 }
                    guard ordre.count >= 2, let a = q[ordre[0]], let b = q[ordre[1]], a.couleur == lui, b.couleur == lui else { continue }
                    let va = valeur(q, ordre[0]), vb = valeur(q, ordre[1])
                    if b.type == .roi, a.type != .pion {
                        l.append(.clouage(clouee: ordre[0], par: k, derriere: ordre[1], absolu: true))
                    } else if a.type != .pion, a.type != .roi, vb > va, vb > t.valeur, vb >= 5 {
                        l.append(.clouage(clouee: ordre[0], par: k, derriere: ordre[1], absolu: false))
                    } else if va > vb, a.type != .pion, b.type != .pion, va > t.valeur,
                              vb > t.valeur || q.attaquants(de: ordre[1], par: lui, occupation: occ & ~ordre[0].bit) == 0 {
                        if a.type == .roi || Echanges.meilleurePrise(de: k, dans: q) == nil {
                            l.append(.enfilade(devant: ordre[0], derriere: ordre[1], par: k))
                        }
                    }
                }
            }
        }
        return l
    }

    /// La pièce jouée libère-t-elle l'action d'une autre sur le roi ou sur une pièce plus précieuse ou non défendue ?
    static func decouverte(_ c: Coup, _ p: Position, _ q: Position) -> Motif? {
        let moi = p.trait, lui = moi.adverse
        for t in [TypePiece.fou, .tour, .dame] {
            for k in Cases64(q.masque(t, moi)) where k != c.arrivee {
                let avant = Attaques.piece(t, moi, k, p.occupation), apres = Attaques.piece(t, moi, k, q.occupation)
                for x in Cases64(apres & ~avant & q.masque(lui)) {
                    guard let ty = q.type(sur: x), ty != .pion, Attaques.entre(k, x) & c.depart.bit != 0 else { continue }
                    if ty == .roi || ty.valeur > t.valeur || q.attaquants(de: x, par: lui) == 0 { return .decouverte(par: k, cible: x) }
                }
            }
        }
        return nil
    }

    /// Pièces (hors pions et roi) attaquées qui n'ont aucune case sûre.
    public static func piegees(_ c: Couleur, dans p: Position) -> [Motif] {
        guard p.trait == c, !p.echec else { return [] }
        return Echanges.enPrise(c, dans: p).filter { $0.piece.type != .pion }.compactMap { e in
            let fuites = p.coupsLegaux(depuis: e.case)
            guard fuites.allSatisfy({ Echanges.gain($0, dans: p) < 0 }) else { return nil }
            // Une défente suffisante par une autre pièce exclut le motif.
            let sauvee = p.coupsLegaux().contains { m in
                m.depart != e.case && !Echanges.enPrise(c, dans: p.apres(m)).contains { $0.gain >= min(e.gain, 200) }
            }
            return sauvee ? nil : .piecePiegee(e.case, e.piece)
        }
    }

    public static func pionsPasses(_ c: Couleur, dans p: Position) -> [Case] {
        let adverses = Array(Cases64(p.masque(.pion, c.adverse)))
        return Cases64(p.masque(.pion, c)).filter { k in
            !adverses.contains { a in
                abs(a.colonne - k.colonne) <= 1 && (c == .blanc ? a.rangee > k.rangee : a.rangee < k.rangee)
            }
        }
    }

    /// Roi sans abri : au moins deux des trois colonnes voisines sans pion ami devant lui, dames ou deux tours adverses présentes.
    public static func roiExpose(_ c: Couleur, dans p: Position) -> Bool {
        guard let r = p.roi(c), p.masque(.dame, c.adverse) != 0,
              p.masque(c.adverse).nonzeroBitCount - p.nombre(.pion, c.adverse) >= 4 else { return false }
        let amis = Array(Cases64(p.masque(.pion, c)))
        let ouvertes = (r.colonne - 1...r.colonne + 1).filter { col in
            guard (0..<8).contains(col) else { return false }
            return !amis.contains { $0.colonne == col && (c == .blanc ? $0.rangee > r.rangee && $0.rangee <= r.rangee + 2 : $0.rangee < r.rangee && $0.rangee >= r.rangee - 2) }
        }
        let centre = r.rangee != (c == .blanc ? 0 : 7)
        return ouvertes.count >= 2 || centre
    }
}
