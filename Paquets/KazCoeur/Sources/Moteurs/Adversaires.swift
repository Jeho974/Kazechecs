import Foundation
import ReglesEchecs

/// Niveaux de Stockfish proposés à l'adversaire, du plus indulgent à la pleine force.
public struct NiveauStockfish: Sendable, Hashable, Codable, Identifiable {
    public var id: Int { rang }
    public var rang: Int
    /// Force approximative sur l'échelle de Stockfish (CCRL Blitz) ; `nil` : force maximale.
    public var elo: Int?
    public var noeuds: Int?
    public static let tous: [NiveauStockfish] = [
        .init(rang: 1, elo: 1320, noeuds: 2_000), .init(rang: 2, elo: 1500, noeuds: 5_000),
        .init(rang: 3, elo: 1700, noeuds: 10_000), .init(rang: 4, elo: 1900, noeuds: 30_000),
        .init(rang: 5, elo: 2100, noeuds: 80_000), .init(rang: 6, elo: 2300, noeuds: 200_000),
        .init(rang: 7, elo: 2500, noeuds: 400_000), .init(rang: 8, elo: 2800, noeuds: 800_000),
        .init(rang: 9, elo: 3100, noeuds: 1_500_000), .init(rang: 10, elo: nil, noeuds: nil),
    ]
}

/// Penchants d'un adversaire : ils modulent les probabilités humaines sans jamais imposer un coup absurde.
public struct StyleJeu: Sendable, Hashable, Codable {
    /// Goût pour les échecs, les prises et l'approche du roi adverse (−1…1).
    public var attaque: Double = 0
    /// Goût pour les échanges de pièces (−1…1).
    public var echanges: Double = 0
    /// Goût pour les poussées de pions (−1…1).
    public var pions: Double = 0
    /// Goût pour la sécurité : roque, développement, pièces protégées (−1…1).
    public var prudence: Double = 0
    /// Dispersion des choix : 1 suit fidèlement les joueurs du niveau.
    public var fantaisie: Double = 1

    public init(attaque: Double = 0, echanges: Double = 0, pions: Double = 0, prudence: Double = 0, fantaisie: Double = 1) {
        self.attaque = attaque; self.echanges = echanges; self.pions = pions; self.prudence = prudence; self.fantaisie = fantaisie
    }

    /// Facteur multiplicatif (borné entre 1/4 et 4) appliqué à la probabilité d'un coup.
    public func poids(_ c: Coup, dans p: Position) -> Double {
        guard let piece = p[c.depart] else { return 1 }
        let q = p.apres(c), adv = p.trait.adverse
        var s = 0.0
        let prise = p.pieceCapturee(par: c)
        if q.echec { s += attaque }
        if prise != nil { s += attaque * 0.4 }
        if let r = p.roi(adv), piece.type != .pion, piece.type != .roi {
            func d(_ a: Case) -> Int { max(abs(a.colonne - r.colonne), abs(a.rangee - r.rangee)) }
            s += attaque * 0.35 * Double(d(c.depart) - d(c.arrivee)).clamped(-2, 2)
        }
        if let k = prise, k.type != .pion, k.type.valeur == piece.type.valeur { s += echanges * 1.2 }
        if piece.type == .pion { s += pions * 0.8 }
        if p.estRoque(c) { s += prudence * 1.2 }
        if piece.type == .roi, !p.estRoque(c), p.roques != [] { s -= prudence * 0.6 }
        if q.attaquants(de: c.arrivee, par: adv) != 0, q.attaquants(de: c.arrivee, par: p.trait) == 0 { s -= prudence * 0.8 }
        return exp(s.clamped(-1.386, 1.386))
    }
}

extension Double {
    func clamped(_ a: Double, _ b: Double) -> Double { Swift.min(Swift.max(self, a), b) }
}

public struct Adversaire: Sendable, Identifiable, Hashable {
    public enum Cerveau: Sendable, Hashable { case maia(elo: Int), stockfish(NiveauStockfish) }
    public var id: String
    public var nom: String
    /// Niveau affiché (échelle Lichess pour Maia).
    public var niveau: Int
    public var cerveau: Cerveau
    public var style: StyleJeu
    public var accroche: String
    public var description: String
    /// Répertoire : suites de coups UCI jouées avec les Blancs et avec les Noirs.
    public var repertoire: [String]
    /// Symbole SF affiché sur la carte.
    public var symbole: String

    /// Prochain coup du répertoire si la partie suit exactement une des lignes connues.
    public func coupDeRepertoire(_ g: Partie, hasard: inout some RandomNumberGenerator) -> Coup? {
        guard g.depart == .initiale else { return nil }
        let n = g.coups.count, joues = g.coups.map(\.uci)
        let camp = n % 2 == 0 ? "b" : "n"
        let suites: [Coup] = repertoire.compactMap { l in
            let m = l.split(separator: " ").map(String.init)
            guard m.first == camp, m.count - 1 > n, Array(m.dropFirst().prefix(n)) == joues else { return nil }
            return Coup(uci: m[n + 1])
        }
        guard let c = suites.randomElement(using: &hasard), g.position.estLegal(c) else { return nil }
        return c
    }

    private static func stock(_ r: Int) -> Cerveau { .stockfish(NiveauStockfish.tous[r - 1]) }

    public static let tous: [Adversaire] = [
        Adversaire(id: "zoe", nom: "Zoé", niveau: 600, cerveau: .maia(elo: 600), style: .init(prudence: -0.3, fantaisie: 1.5),
                   accroche: "Découvre le jeu", description: "Zoé vient d'apprendre les règles. Elle avance ses pions, oublie parfois une pièce, et sourit toujours.",
                   repertoire: ["b e2e4", "b a2a4", "b h2h4", "n e2e4 e7e5", "n d2d4 d7d5"], symbole: "sun.max"),
        Adversaire(id: "rose", nom: "Mamie Rose", niveau: 800, cerveau: .maia(elo: 800), style: .init(attaque: -0.4, prudence: 0.8, fantaisie: 1.2),
                   accroche: "Prudente et patiente", description: "Elle protège tout, roque tôt et attend ton erreur, une tasse de café Bourbon à la main.",
                   repertoire: ["b d2d4 d7d5 g1f3 g8f6 e2e3", "b d2d4 g8f6 g1f3 e7e6 e2e3", "n e2e4 e7e5 g1f3 b8c6 f1c4 f8c5", "n d2d4 d7d5 c2c4 e7e6"], symbole: "cup.and.saucer"),
        Adversaire(id: "tipaul", nom: "Ti-Paul", niveau: 1000, cerveau: .maia(elo: 1000), style: .init(attaque: 1, prudence: -0.8, fantaisie: 1.1),
                   accroche: "Cherche le mat éclair", description: "Il sort la dame au troisième coup et vise f7. Tiens bon : son attaque s'essouffle vite.",
                   repertoire: ["b e2e4 e7e5 d1h5 b8c6 f1c4", "b e2e4 e7e5 f1c4 b8c6 d1h5", "b e2e4 c7c5 f1c4 e7e6 d1h5", "n e2e4 e7e5 g1f3 d8f6", "n d2d4 e7e5"], symbole: "bolt"),
        Adversaire(id: "maeva", nom: "Maéva", niveau: 1200, cerveau: .maia(elo: 1200), style: .init(attaque: 0.4, prudence: 0.3),
                   accroche: "Fidèle à l'Italienne", description: "Un développement classique, des pièces actives et le goût des fourchettes.",
                   repertoire: ["b e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 c2c3 g8f6 d2d3", "b e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3", "b e2e4 c7c5 g1f3 d7d6 f1c4", "n e2e4 e7e5 g1f3 b8c6 f1c4 g8f6", "n d2d4 d7d5 c2c4 c7c6"], symbole: "leaf"),
        Adversaire(id: "expedit", nom: "Expédit", niveau: 1350, cerveau: .maia(elo: 1350), style: .init(attaque: -0.3, pions: -0.2, prudence: 0.9),
                   accroche: "Solide comme le basalte", description: "Système de Londres avec les Blancs, Caro-Kann avec les Noirs : il ne laisse aucune prise facile.",
                   repertoire: ["b d2d4 d7d5 c1f4 g8f6 e2e3 e7e6 g1f3", "b d2d4 g8f6 c1f4 g7g6 e2e3 f8g7 g1f3", "n e2e4 c7c6 d2d4 d7d5 b1c3 d5e4 c3e4 c8f5", "n e2e4 c7c6 d2d4 d7d5 e4e5 c8f5", "n d2d4 d7d5 c2c4 c7c6 g1f3 g8f6"], symbole: "shield"),
        Adversaire(id: "lina", nom: "Lina", niveau: 1500, cerveau: .maia(elo: 1500), style: .init(attaque: 0.9, echanges: -0.6, pions: 0.2, prudence: -0.4),
                   accroche: "Reine des gambits", description: "Elle offre un pion pour l'initiative dès l'ouverture. Accepte, mais développe-toi vite.",
                   repertoire: ["b e2e4 e7e5 f2f4 e5f4 g1f3", "b e2e4 e7e5 f2f4 d7d5 e4d5", "b e2e4 c7c5 d2d4 c5d4 c2c3", "n e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5 d7d5", "n d2d4 g8f6 c2c4 c7c5 d4d5 b7b5"], symbole: "flame"),
        Adversaire(id: "yvan", nom: "Yvan", niveau: 1650, cerveau: .maia(elo: 1650), style: .init(attaque: 0.5, echanges: -0.3, pions: 0.5),
                   accroche: "Sicilienne et contre-attaque", description: "Il accepte les positions déséquilibrées et lance ses pions sur l'aile opposée.",
                   repertoire: ["b e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 g7g6 c1e3", "b e2e4 e7e5 g1f3 b8c6 d2d4 e5d4 f3d4", "n e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 g7g6", "n d2d4 g8f6 c2c4 g7g6 b1c3 f8g7 e2e4 d7d6"], symbole: "wind"),
        Adversaire(id: "soraya", nom: "Soraya", niveau: 1800, cerveau: .maia(elo: 1800), style: .init(attaque: -0.3, echanges: 1, prudence: 0.4, fantaisie: 0.9),
                   accroche: "Spécialiste des finales", description: "Elle échange tout ce qu'elle peut et te bat avec un pion de plus, sans se presser.",
                   repertoire: ["b e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5c6 d7c6 e1g1", "b e2e4 c7c6 d2d4 d7d5 e4d5 c6d5 f1d3", "b e2e4 e7e6 d2d4 d7d5 e4d5 e6d5 g1f3", "n e2e4 e7e5 g1f3 b8c6 f1b5 g8f6 e1g1 f6e4 d2d4 e4d6", "n d2d4 d7d5 c2c4 d5c4 g1f3 g8f6 e2e3 e7e6"], symbole: "hourglass"),
        Adversaire(id: "anselme", nom: "Anselme", niveau: 1950, cerveau: .maia(elo: 1950), style: .init(attaque: -0.2, pions: 0.3, prudence: 0.6, fantaisie: 0.9),
                   accroche: "Joueur de position", description: "Anglaise, fianchettos et petites pressions : il gagne case après case.",
                   repertoire: ["b c2c4 e7e5 b1c3 g8f6 g2g3 d7d5 c4d5 f6d5 f1g2", "b c2c4 g8f6 b1c3 e7e6 g1f3 d7d5 d2d4", "b g1f3 d7d5 g2g3 g8f6 f1g2", "n e2e4 e7e6 d2d4 d7d5 b1c3 f8b4", "n d2d4 g8f6 c2c4 e7e6 b1c3 f8b4", "n d2d4 g8f6 c2c4 e7e6 g1f3 b7b6"], symbole: "mountain.2"),
        Adversaire(id: "kalou", nom: "Kalou", niveau: 2150, cerveau: .maia(elo: 2150), style: .init(attaque: 1, echanges: -0.7, pions: 0.3, prudence: -0.2, fantaisie: 0.9),
                   accroche: "Attaque comme la houle", description: "Najdorf et attaques à la baïonnette. Un seul coup passif et la vague arrive.",
                   repertoire: ["b e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6 c1g5", "b e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 b2b4", "b e2e4 c7c6 d2d4 d7d5 e4e5 c8f5 g2g4", "n e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6", "n d2d4 g8f6 c2c4 g7g6 b1c3 f8g7 e2e4 d7d6 g1f3 e8g8"], symbole: "water.waves"),
        Adversaire(id: "techer", nom: "Docteur Técher", niveau: 2400, cerveau: .maia(elo: 2400), style: .init(echanges: 0.2, prudence: 0.4, fantaisie: 0.75),
                   accroche: "Précision clinique", description: "Une préparation profonde et très peu d'erreurs. Il punit la moindre imprécision.",
                   repertoire: ["b d2d4 d7d5 c2c4 e7e6 b1c3 g8f6 c4d5 e6d5 c1g5", "b d2d4 g8f6 c2c4 g7g6 b1c3 d7d5 c4d5 f6d5 e2e4", "b d2d4 g8f6 c2c4 e7e6 b1c3 f8b4 d1c2", "n e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7", "n d2d4 d7d5 c2c4 e7e6 b1c3 g8f6 c1g5 f8e7", "n c2c4 e7e5 b1c3 g8f6"], symbole: "stethoscope"),
        Adversaire(id: "fournaise", nom: "La Fournaise", niveau: 3190, cerveau: stock(9), style: .init(),
                   accroche: "Le volcan, c'est Stockfish", description: "Un moteur de calcul presque sans limite. À affronter pour apprendre, pas pour gagner.",
                   repertoire: [], symbole: "mountain.2.fill"),
    ]
}

extension Adversaire {
    /// Stockfish à un niveau donné (1…10), sans personnage ni répertoire.
    public static func stockfish(_ n: Int) -> Adversaire {
        let l = NiveauStockfish.tous[min(max(n, 1), 10) - 1]
        return Adversaire(id: "stockfish-\(l.rang)", nom: "Stockfish, niveau \(l.rang)", niveau: l.elo ?? 3500, cerveau: .stockfish(l), style: .init(),
                          accroche: l.elo.map { "Environ \($0)" } ?? "Force maximale", description: "Le moteur de référence, à force réglable.", repertoire: [], symbole: "cpu")
    }
}

/// Temps de réflexion crédible : bref si le coup est évident, plus long si la position est difficile.
public enum Reflexion {
    /// - restant: temps à la pendule de l'adversaire (`nil` sans limite).
    /// - evidence: probabilité du coup le plus naturel (0…1).
    public static func duree(numeroCoup: Int, evidence: Double, restant: Duration?, increment: Duration = .zero, forcee: Bool = false,
                             hasard: inout some RandomNumberGenerator) -> Duration {
        let alea = Double.random(in: 0.6...1.5, using: &hasard)
        var s: Double
        if forcee { s = 0.5 }
        else if numeroCoup <= 6 { s = 0.8 }
        else { s = 1.0 + 4.0 * (1 - evidence.clamped(0, 1)) }
        s *= alea
        if let restant {
            let r = Double(restant.components.seconds) + Double(restant.components.attoseconds) / 1e18
            let i = Double(increment.components.seconds)
            // Jamais plus d'un trentième du temps restant, incrément compris.
            s = min(s, max(0.1, r / 30 + i * 0.6))
        }
        return .milliseconds(Int(s * 1000))
    }
}
