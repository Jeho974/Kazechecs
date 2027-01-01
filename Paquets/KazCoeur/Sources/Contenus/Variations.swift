import ReglesEchecs

/// Arbre des variantes d'une ou plusieurs ouvertures : les lignes qui commencent pareil partagent leurs premiers coups.
public struct ArbreVariantes: Sendable {
    public struct Suite: Sendable, Hashable, Identifiable {
        public var id: Coup { coup }
        public var coup: Coup
        /// Rangs des lignes qui passent par ce coup.
        public var lignes: [Int]
    }
    public let lignes: [[Coup]]
    public init(_ l: [[Coup]]) { lignes = l }
    public init(_ l: [Ouverture.Ligne]) { self.init(l.map { $0.coups.compactMap { Coup(uci: $0) } }) }

    /// Lignes compatibles avec les coups déjà joués.
    public func compatibles(_ joues: [Coup]) -> [Int] { lignes.indices.filter { lignes[$0].starts(with: joues) } }
    /// Coups qui prolongent la position, le plus fourni d'abord.
    public func suites(apres joues: [Coup]) -> [Suite] {
        var l: [Suite] = []
        for i in compatibles(joues) where lignes[i].count > joues.count {
            let c = lignes[i][joues.count]
            if let k = l.firstIndex(where: { $0.coup == c }) { l[k].lignes.append(i) } else { l.append(Suite(coup: c, lignes: [i])) }
        }
        return l.enumerated().sorted { ($1.element.lignes.count, $0.offset) < ($0.element.lignes.count, $1.offset) }.map(\.element)
    }
    /// Réponse de l'adversaire : chaque variante a la même chance, moins celles déjà vues.
    public func reponse(apres joues: [Coup], vues: Set<Int> = [], _ g: inout some RandomNumberGenerator) -> Coup? {
        let l = compatibles(joues).filter { lignes[$0].count > joues.count }, neuves = l.filter { !vues.contains($0) }
        return (neuves.isEmpty ? l : neuves).randomElement(using: &g).map { lignes[$0][joues.count] }
    }
}

/// Les quatre parties d'un répertoire.
public enum RayonRepertoire: Int, Sendable, CaseIterable, Identifiable {
    case blancs, contreE4, contreD4, contreAutres
    public var id: Int { rawValue }
    public var nom: String {
        switch self {
        case .blancs: "Avec les Blancs"
        case .contreE4: "Noirs contre 1. e4"
        case .contreD4: "Noirs contre 1. d4"
        case .contreAutres: "Noirs contre le reste"
        }
    }
    public init(camp: Couleur, coups: [String]) {
        self = camp == .blanc ? .blancs : coups.first == "e2e4" ? .contreE4 : coups.first == "d2d4" ? .contreD4 : .contreAutres
    }
}

/// Positions voisines d'une finale : mêmes pièces, même but, autre emplacement.
public enum VariantesFinale {
    /// Colonnes retournées, sans rien changer au résultat : aucune des finales n'a de droit de roque.
    public static func symetrique(_ p: Position) -> Position {
        var q = Position()
        for (k, pc) in p.pieces { q[Case(k.index ^ 7)] = pc }
        q.definirTrait(p.trait)
        return q
    }
    /// Couleurs échangées : le même problème, joué avec l'autre camp.
    public static func autreCouleur(_ p: Position) -> Position { p.miroir }

    /// Pièces replacées au hasard, pions inchangés. La position est légale ; le moteur doit encore confirmer que le but tient toujours.
    public static func aleatoire(_ p: Position, _ g: inout some RandomNumberGenerator) -> Position? {
        let pieces = p.pieces, pions = pieces.filter { $0.1.type == .pion }, autres = pieces.filter { $0.1.type != .pion }
        for _ in 0..<60 {
            var q = Position(), prises = Set(pions.map(\.0))
            for (k, pc) in pions { q[k] = pc }
            for (k, pc) in autres {
                // Sans pion, tout l'échiquier convient ; avec des pions, la structure de la finale est gardée.
                let l = Case.toutes.filter { c in
                    !prises.contains(c) && (pions.isEmpty || max(abs(c.colonne - k.colonne), abs(c.rangee - k.rangee)) <= 2)
                        && (pc.type != .fou || c.estClaire == k.estClaire)
                }
                guard let c = l.randomElement(using: &g) else { return nil }
                prises.insert(c); q[c] = pc
            }
            q.definirTrait(p.trait)
            // Ni pièce offerte d'entrée, ni échec : le but doit rester à trouver.
            guard (try? q.valider()) != nil, !q.echec, !q.coupsLegaux().isEmpty, q.pieces != pieces,
                  !q.coupsLegaux().contains(where: { q.pieceCapturee(par: $0) != nil }),
                  let r = q.passer(), !r.coupsLegaux().contains(where: { r.pieceCapturee(par: $0) != nil }) else { continue }
            return q
        }
        return nil
    }
}

private func != (a: [(Case, Piece)], b: [(Case, Piece)]) -> Bool { a.count != b.count || zip(a, b).contains { $0.0 != $1.0 || $0.1 != $1.1 } }
