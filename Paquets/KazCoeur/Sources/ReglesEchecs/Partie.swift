import Foundation

public enum Resultat: String, Sendable, Codable, CaseIterable {
    case blancs = "1-0", noirs = "0-1", nulle = "1/2-1/2", enCours = "*"
    public static func victoire(_ c: Couleur) -> Resultat { c == .blanc ? .blancs : .noirs }
    public var vainqueur: Couleur? { self == .blancs ? .blanc : self == .noirs ? .noir : nil }
}

public enum RaisonFin: String, Sendable, Codable {
    case mat, pat, materielInsuffisant, positionMorte, tripleRepetition, quintupleRepetition, cinquanteCoups, soixanteQuinzeCoups
    case abandon, temps, tempsSansMateriel, accord

    public var texte: String {
        switch self {
        case .mat: "échec et mat"
        case .pat: "pat"
        case .materielInsuffisant: "matériel insuffisant"
        case .positionMorte: "position bloquée, plus aucun mat possible"
        case .tripleRepetition: "triple répétition"
        case .quintupleRepetition: "quintuple répétition"
        case .cinquanteCoups: "règle des 50 coups"
        case .soixanteQuinzeCoups: "règle des 75 coups"
        case .abandon: "abandon"
        case .temps: "temps écoulé"
        case .tempsSansMateriel: "temps écoulé, sans matériel pour mater"
        case .accord: "accord mutuel"
        }
    }
}

public struct FinDePartie: Sendable, Codable, Equatable {
    public var resultat: Resultat
    public var raison: RaisonFin
    public init(_ resultat: Resultat, _ raison: RaisonFin) { self.resultat = resultat; self.raison = raison }
}

/// Déroulement linéaire d'une partie, avec l'historique nécessaire aux répétitions.
public struct Partie: Sendable, Codable, Equatable {
    public private(set) var depart: Position
    public private(set) var coups: [Coup] = []
    public private(set) var positions: [Position]

    public init(depart: Position = .initiale) { self.depart = depart; positions = [depart] }
    public init?(depart: Position = .initiale, coupsUCI: [String]) {
        self.init(depart: depart)
        for u in coupsUCI { guard let c = Coup(uci: u), jouer(c) else { return nil } }
    }

    public var position: Position { positions[positions.count - 1] }

    /// Joue un coup s'il est légal et si la partie n'est pas terminée d'office.
    @discardableResult public mutating func jouer(_ c: Coup) -> Bool {
        guard let p = position.jouer(c) else { return false }
        coups.append(c); positions.append(p)
        return true
    }
    @discardableResult public mutating func annuler() -> Coup? {
        guard let c = coups.popLast() else { return nil }
        positions.removeLast()
        return c
    }

    /// Nombre d'apparitions de la position actuelle.
    public var repetitions: Int {
        let k = position.cle
        // Inutile de remonter au-delà du dernier coup irréversible.
        let n = min(position.demiCoups, positions.count - 1)
        return positions.suffix(n + 1).reduce(0) { $0 + ($1.trait == position.trait && $1.cle == k ? 1 : 0) }
    }

    /// Fin automatique (sans réclamation) : mat, pat, matériel, quintuple répétition, 75 coups.
    public var finAutomatique: FinDePartie? {
        let p = position
        if p.coupsLegaux().isEmpty {
            return p.echec ? FinDePartie(.victoire(p.trait.adverse), .mat) : FinDePartie(.nulle, .pat)
        }
        if p.materielInsuffisant { return FinDePartie(.nulle, .materielInsuffisant) }
        if p.positionBloquee { return FinDePartie(.nulle, .positionMorte) }
        if p.demiCoups >= 150 { return FinDePartie(.nulle, .soixanteQuinzeCoups) }
        if repetitions >= 5 { return FinDePartie(.nulle, .quintupleRepetition) }
        return nil
    }
    /// Nulle que le joueur au trait peut réclamer.
    public var nulleReclamable: RaisonFin? {
        if position.demiCoups >= 100 { return .cinquanteCoups }
        if repetitions >= 3 { return .tripleRepetition }
        return nil
    }

    // Seuls le départ et les coups sont enregistrés.
    enum Cles: String, CodingKey { case depart, coups }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Cles.self)
        let d = try c.decode(Position.self, forKey: .depart)
        let u = try c.decode([String].self, forKey: .coups)
        guard let p = Partie(depart: d, coupsUCI: u) else {
            throw DecodingError.dataCorruptedError(forKey: .coups, in: c, debugDescription: "coup illégal")
        }
        self = p
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Cles.self)
        try c.encode(depart, forKey: .depart)
        try c.encode(coups.map(\.uci), forKey: .coups)
    }
}
