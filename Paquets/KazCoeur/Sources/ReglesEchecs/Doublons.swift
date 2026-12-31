import Foundation

/// Ce qui distingue une partie d'une autre : son identifiant officiel s'il existe, sinon ses métadonnées et ses coups.
public struct IdentitePartie: Sendable, Hashable, Codable {
    /// Adresse de la partie sur Lichess ou Chess.com, ou identifiant d'une partie exportée par l'app.
    public var officiel: String?
    /// Joueurs, coups, position de départ, date, heure, ronde et tournoi.
    public var signature: String
    /// Joueurs, coups, position de départ et jour : tout ce que gardait la version 1.0.0.
    public var faible: String

    /// En-tête écrit dans les PGN exportés, pour reconnaître une partie de l'app.
    public static let entete = "KazEchecsId"

    public init(entetes e: [String: String], blancs: String, noirs: String, coups: String, fen: String?, jour: String) {
        func net(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: "?", with: "") }
        officiel = Self.officiel(e)
        let base = [net(blancs), net(noirs), fen ?? "", coups]
        faible = (base + [jour]).joined(separator: "|")
        signature = (base + [net(e["UTCDate"] ?? e["Date"]), net(e["UTCTime"] ?? e["StartTime"] ?? e["Time"]), net(e["Round"]), net(e["Event"])]).joined(separator: "|")
    }

    private static func officiel(_ e: [String: String]) -> String? {
        if let k = e[entete], !k.isEmpty { return k }
        return ["Link", "GameURL", "Site"].lazy.compactMap { e[$0].flatMap(adresse) }.first
    }
    /// Adresse canonique d'une partie, ou `nil` si ce n'est pas celle d'une partie précise.
    public static func adresse(_ s: String) -> String? {
        guard let u = URLComponents(string: s), let h = u.host?.lowercased() else { return nil }
        let c = u.path.split(separator: "/").map(String.init)
        if h == "lichess.org" || h == "www.lichess.org" {
            if c.first == "study", c.count == 3 { return "https://lichess.org/study/\(c[1])/\(c[2])" }
            // Huit caractères pour la partie ; les suivants désignent un joueur.
            guard let k = c.first, k.count == 8 || k.count == 12, k.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
            // « https://lichess.org/analysis » a aussi huit lettres.
            return ["analysis", "practice", "training", "broadcast"].contains(k.lowercased()) ? nil : "https://lichess.org/\(k.prefix(8))"
        }
        if h == "chess.com" || h.hasSuffix(".chess.com") {
            guard let i = c.firstIndex(where: { $0 == "live" || $0 == "daily" }), c.contains("game"), let n = c.dropFirst(i + 1).last(where: { !$0.isEmpty && $0.allSatisfy(\.isNumber) }) else { return nil }
            return "https://www.chess.com/game/\(c[i])/\(n)"
        }
        return nil
    }
}

/// Repère les parties déjà présentes, dans la bibliothèque comme dans le fichier en cours de lecture.
public struct Doublons: Sendable {
    private var officiels: Set<String> = []
    /// Signature → identifiant officiel de la partie connue, vide si elle n'en a pas.
    private var signatures: [String: Set<String>] = [:]
    /// Parties connues sans signature (version 1.0.0 ou jouées dans l'app).
    private var faibles: Set<String> = []
    /// Les mêmes, quand elles ont une adresse : seule une partie sans adresse peut leur être comparée par ses coups.
    private var faiblesAvecAdresse: Set<String> = []

    public init() {}
    public mutating func connaitre(_ i: IdentitePartie, ancienne: Bool = false) {
        if let o = i.officiel { officiels.insert(o) }
        if ancienne { if i.officiel == nil { faibles.insert(i.faible) } else { faiblesAvecAdresse.insert(i.faible) } } else { signatures[i.signature, default: []].insert(i.officiel ?? "") }
    }
    public func contient(_ i: IdentitePartie) -> Bool {
        if let o = i.officiel, officiels.contains(o) { return true }
        if faibles.contains(i.faible) || (i.officiel == nil && faiblesAvecAdresse.contains(i.faible)) { return true }
        guard let memes = signatures[i.signature] else { return false }
        // Deux identifiants officiels différents désignent deux vraies parties, même si tout le reste est pareil.
        return i.officiel == nil || memes.contains("")
    }
    /// Ajoute la partie et renvoie `true` si elle est nouvelle.
    public mutating func nouvelle(_ i: IdentitePartie) -> Bool {
        if contient(i) { return false }
        connaitre(i)
        return true
    }
}
