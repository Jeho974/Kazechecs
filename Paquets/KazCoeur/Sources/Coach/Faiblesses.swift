import Foundation
import Moteurs
import ReglesEchecs

/// Erreurs que le coach sait reconnaître. Chacune repose sur une vérification sur l'échiquier ou sur la variante du moteur.
public enum Faiblesse: String, Sendable, Codable, CaseIterable, Identifiable {
    case pieceEnPrise, fourchette, clouage, enfilade, decouverte, matManque, menaceIgnoree, echangeDefavorable
    case developpement, roiExpose, dameSortie, structure, finale, avantagePerdu, tempsPresse, prophylaxie
    public var id: String { rawValue }

    public var nom: String {
        switch self {
        case .pieceEnPrise: "Pièces laissées en prise"
        case .fourchette: "Fourchettes et attaques doubles"
        case .clouage: "Clouages"
        case .enfilade: "Enfilades"
        case .decouverte: "Attaques à la découverte"
        case .matManque: "Mats manqués"
        case .menaceIgnoree: "Menaces ignorées"
        case .echangeDefavorable: "Échanges défavorables"
        case .developpement: "Développement en retard"
        case .roiExpose: "Roi exposé"
        case .dameSortie: "Dame sortie trop tôt"
        case .structure: "Pions affaiblis"
        case .finale: "Fautes en finale"
        case .avantagePerdu: "Avantage laissé échapper"
        case .tempsPresse: "Erreurs à court de temps"
        case .prophylaxie: "Plan adverse non anticipé"
        }
    }
    /// Comment reconnaître la situation la prochaine fois.
    public var repere: String {
        switch self {
        case .pieceEnPrise: "Avant de lâcher ta pièce, compte les attaquants et les défenseurs de chacune des tiennes."
        case .fourchette: "Cherche les cases d'où une seule pièce en vise deux, surtout avec un cavalier."
        case .clouage: "Méfie-toi quand une pièce, le roi ou la dame sont alignés sur une colonne, une rangée ou une diagonale."
        case .enfilade: "Deux pièces de valeur sur la même ligne : regarde qui peut les viser de loin."
        case .decouverte: "Quand une pièce en cache une autre, demande-toi ce qui se passe si la première bouge."
        case .matManque: "Regarde tous les échecs avant tout autre coup."
        case .menaceIgnoree: "Après chaque coup adverse, demande-toi ce qu'il menace."
        case .echangeDefavorable: "Calcule l'échange jusqu'au bout : qui reprend en dernier, et avec quoi ?"
        case .developpement: "Dans l'ouverture, sors une nouvelle pièce à chaque coup, sauf urgence."
        case .roiExpose: "Garde un rempart de pions devant ton roi tant que les dames sont là."
        case .dameSortie: "Sors d'abord cavaliers et fous : une dame attaquée fait perdre des temps."
        case .structure: "Un pion ne recule jamais : vérifie s'il restera défendable par un autre pion."
        case .finale: "En finale, active ton roi et compte les coups jusqu'à la promotion."
        case .avantagePerdu: "Avec l'avantage, simplifie et supprime d'abord les menaces adverses."
        case .tempsPresse: "Garde du temps : joue plus vite les coups évidents du début."
        case .prophylaxie: "Demande-toi : que jouerait l'adversaire si c'était encore à lui ?"
        }
    }
}

/// Une erreur reconnue dans une partie.
public struct ErreurReconnue: Sendable, Hashable {
    public enum Role: String, Sendable, Hashable, Codable { case subie, manquee, commise }
    public var faiblesse: Faiblesse
    /// L'adversaire en profite, le joueur l'a laissée passer, ou le coup lui-même en est la cause.
    public var role: Role
    public init(_ f: Faiblesse, _ r: Role) { faiblesse = f; role = r }
}

public enum DetecteurErreurs {
    /// Seuil de menace sérieuse : au moins une pièce mineure contre un pion.
    static let serieux = 200

    /// Erreurs portées par un coup analysé, la plus parlante d'abord.
    /// - temps: secondes restantes après le coup, et temps de départ.
    public static func reconnaitre(_ a: CoupAnalyse, temps: (reste: Double, depart: Double)? = nil) -> [ErreurReconnue] {
        var l: [ErreurReconnue] = []
        func noter(_ f: Faiblesse, _ r: ErreurReconnue.Role) { if !l.contains(where: { $0.faiblesse == f }) { l.append(.init(f, r)) } }
        let p = a.position, moi = p.trait, q = p.apres(a.coup), calme = p.pieceCapturee(par: a.coup) == nil && !q.echec && a.coup.promotion == nil
        // Un mat court laissé passer compte, même si la position reste gagnante.
        if let m = a.avant.mat, (1...3).contains(m), !((a.apres.mat ?? -1) > 0), !q.estMat { noter(.matManque, .manquee) }
        guard a.qualite.estFaute else { return l }

        let punition = a.refutation.first.flatMap { r in q.estLegal(r) ? Explicateur.decrire(r, suite: a.refutation, dans: q, evaluation: a.apres.inverse)?.motif : nil }
        // Le mat ou le gain adverse était déjà visible avant le coup.
        let menaces = Menace.contre(moi, dans: p) ?? []
        if let r = a.refutation.first, menaces.contains(where: { m in m.coup == r && (m.nature == .mat || gain(m) >= serieux) }) { noter(.menaceIgnoree, .subie) }
        if let m = punition { motif(m, .subie) }
        else if p.pieceCapturee(par: a.coup) != nil, Echanges.gain(a.coup, dans: p) <= -100 { noter(.echangeDefavorable, .commise) }
        if case .pieceEnPrise = punition, p.pieceCapturee(par: a.coup) != nil, a.refutation.first?.arrivee == a.coup.arrivee {
            // Reprise sur la case de l'échange : c'est l'échange qui était mauvais.
            l.removeAll { $0.faiblesse == .pieceEnPrise }; noter(.echangeDefavorable, .commise)
        }
        // Coup calme alors que le même coup fort existait déjà : le plan adverse était prévisible.
        if calme, !l.contains(where: { $0.faiblesse == .menaceIgnoree }), let r = a.refutation.first, let passe = p.passer(), passe.estLegal(r), passe.pieceCapturee(par: r) == nil,
           Detecteurs.apres(r, dans: passe).contains(where: { m in Detecteurs.apres(r, dans: q).contains { $0.theme == m.theme } }) { noter(.prophylaxie, .subie) }
        if let b = a.meilleure.first, b != a.coup, p.estLegal(b), let m = Explicateur.decrire(b, suite: a.meilleure, dans: p, evaluation: a.avant)?.motif { motif(m, .manquee) }

        func motif(_ m: Motif, _ r: ErreurReconnue.Role) {
            switch m {
            case .mat, .matDuCouloir: if r == .manquee, (a.avant.mat ?? 9) <= 3 { noter(.matManque, r) }
            case .pieceEnPrise, .piecePiegee: if r == .subie { noter(.pieceEnPrise, r) }
            case .fourchette, .echecDouble: noter(.fourchette, r)
            case .clouage: noter(.clouage, r)
            case .enfilade: noter(.enfilade, r)
            case .decouverte: noter(.decouverte, r)
            case .promotion, .pionPasse: break
            case .roiExpose: noter(.roiExpose, r)
            }
        }
        // Causes positionnelles, seulement si aucun motif tactique n'explique mieux la perte.
        if a.phase == .ouverture, calme {
            let mineures = nonDeveloppees(moi, p)
            if p.type(sur: a.coup.depart) == .dame, mineures >= 3 { noter(.dameSortie, .commise) }
            else if l.isEmpty, mineures >= 2, !developpe(a.coup, p), let b = a.meilleure.first, developpe(b, p) { noter(.developpement, .commise) }
        }
        if a.phase != .finale, Detecteurs.roiExpose(moi, dans: q), !Detecteurs.roiExpose(moi, dans: p) { noter(.roiExpose, .commise) }
        if l.isEmpty, pionsFaibles(moi, q) > pionsFaibles(moi, p) { noter(.structure, .commise) }
        if a.phase == .finale { noter(.finale, .commise) }
        if a.avant.probabiliteDeGain >= 0.8, a.apres.probabiliteDeGain < 0.65 { noter(.avantagePerdu, .commise) }
        if let t = temps, t.depart > 0, t.reste < max(10, t.depart * 0.1) { noter(.tempsPresse, .commise) }
        return l
    }
    static func gain(_ m: Menace) -> Int { if case .gain(let g) = m.nature { g } else { .max } }

    /// Cavaliers et fous encore sur leur rangée de départ.
    public static func nonDeveloppees(_ c: Couleur, _ p: Position) -> Int {
        ((p.masque(.cavalier, c) | p.masque(.fou, c)) & (c == .blanc ? 0xFF : 0xFF << 56)).nonzeroBitCount
    }
    /// Le coup sort une pièce mineure ou roque.
    static func developpe(_ c: Coup, _ p: Position) -> Bool {
        p.estRoque(c) || ([.cavalier, .fou].contains(p.type(sur: c.depart)) && c.depart.rangee == (p.trait == .blanc ? 0 : 7))
    }
    /// Pions doublés et pions isolés.
    public static func pionsFaibles(_ c: Couleur, _ p: Position) -> Int {
        var n = [Int](repeating: 0, count: 8)
        for k in Cases64(p.masque(.pion, c)) { n[k.colonne] += 1 }
        return (0..<8).reduce(0) { s, i in
            guard n[i] > 0 else { return s }
            let isole = (i == 0 || n[i - 1] == 0) && (i == 7 || n[i + 1] == 0)
            return s + n[i] - 1 + (isole ? 1 : 0)
        }
    }
}

/// Fréquence d'une erreur sur les dernières parties analysées.
public struct Habitude: Sendable, Hashable, Identifiable {
    public var id: Faiblesse { faiblesse }
    public var faiblesse: Faiblesse
    /// Nombre de fois, et parties différentes concernées.
    public var fois: Int
    public var parties: Int
    public var surParties: Int
    /// Chances de gain perdues, en points, cumulées.
    public var cout: Double
    public var derniere: Date
    /// Revient dans plusieurs parties, et non par accident.
    public var estRecurrente: Bool { fois >= 3 && parties >= 2 && Double(parties) >= 0.2 * Double(surParties) }

    /// `l` : une entrée par partie analysée, avec ses erreurs. Les habitudes les plus coûteuses viennent d'abord.
    public static func resumer(_ l: [(date: Date, erreurs: [(ErreurReconnue, perte: Double)])]) -> [Habitude] {
        var h: [Faiblesse: Habitude] = [:]
        for g in l {
            for f in Set(g.erreurs.map(\.0.faiblesse)) {
                let e = g.erreurs.filter { $0.0.faiblesse == f }
                var x = h[f] ?? Habitude(faiblesse: f, fois: 0, parties: 0, surParties: l.count, cout: 0, derniere: g.date)
                x.fois += e.count; x.parties += 1; x.cout += e.reduce(0) { $0 + $1.perte }; x.derniere = max(x.derniere, g.date)
                h[f] = x
            }
        }
        return h.values.sorted { ($0.estRecurrente ? 1 : 0, $0.cout, $0.faiblesse.rawValue) > ($1.estRecurrente ? 1 : 0, $1.cout, $1.faiblesse.rawValue) }
    }
}

/// Temps restant après chaque coup d'une partie chronométrée.
public enum Rythme {
    /// - passes: secondes passées sur chaque demi-coup.
    public static func restants(_ passes: [Double], depart: Double, increment: Double) -> [Double] {
        var r = [depart, depart]
        return passes.enumerated().map { i, t in r[i % 2] = max(0, r[i % 2] - t) + increment; return r[i % 2] }
    }
}
