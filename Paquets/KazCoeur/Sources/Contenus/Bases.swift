import CSQLite
import Foundation
import ReglesEchecs

/// Accès minimal à une base SQLite en lecture seule.
final class LecteurSQLite {
    private var base: OpaquePointer?
    init(_ url: URL) throws {
        // `immutable=1` : aucun verrou ni journal, la base est dans le bundle signé.
        var c = URLComponents(); c.scheme = "file"; c.path = url.path; c.queryItems = [URLQueryItem(name: "immutable", value: "1")]
        guard sqlite3_open_v2(c.string ?? url.path, &base, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK else {
            sqlite3_close_v2(base); throw ErreurBase.ouverture(url.lastPathComponent)
        }
    }
    deinit { sqlite3_close_v2(base) }

    enum Valeur { case entier(Int), texte(String) }
    struct Ligne {
        fileprivate let r: OpaquePointer
        func entier(_ i: Int32) -> Int { Int(sqlite3_column_int64(r, i)) }
        func texte(_ i: Int32) -> String { sqlite3_column_text(r, i).map { String(cString: $0) } ?? "" }
    }
    func lire<T>(_ sql: String, _ v: [Valeur] = [], _ f: (Ligne) -> T) throws -> [T] {
        var r: OpaquePointer?
        guard sqlite3_prepare_v2(base, sql, -1, &r, nil) == SQLITE_OK, let r else { throw ErreurBase.requete(String(cString: sqlite3_errmsg(base))) }
        defer { sqlite3_finalize(r) }
        let transitoire = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, x) in v.enumerated() {
            switch x {
            case .entier(let n): sqlite3_bind_int64(r, Int32(i + 1), sqlite3_int64(n))
            case .texte(let s): sqlite3_bind_text(r, Int32(i + 1), s, -1, transitoire)
            }
        }
        var l: [T] = []
        while true {
            switch sqlite3_step(r) {
            case SQLITE_ROW: l.append(f(Ligne(r: r)))
            case SQLITE_DONE: return l
            default: throw ErreurBase.requete(String(cString: sqlite3_errmsg(base)))
            }
        }
    }
}

public enum ErreurBase: Error, LocalizedError {
    case ouverture(String), requete(String)
    public var errorDescription: String? {
        switch self {
        case .ouverture(let n): "La base « \(n) » est illisible."
        case .requete: "La lecture de la base a échoué."
        }
    }
}

public struct Puzzle: Sendable, Hashable, Identifiable, Codable {
    public var numero: Int
    /// Identifiant Lichess.
    public var id: String
    /// Position avant le coup de l'adversaire.
    public var fen: String
    /// Le premier coup est celui de l'adversaire ; la solution commence au deuxième.
    public var coups: [Coup]
    public var classement: Int

    public var avant: Position { try! Position(fen: fen) }
    /// Position à résoudre.
    public var depart: Position { avant.apres(coups[0]) }
    public var solution: [Coup] { Array(coups.dropFirst()) }
    public var camp: Couleur { avant.trait.adverse }
}

public struct ThemePuzzle: Sendable, Hashable, Identifiable {
    public var id: String
    public var nombre: Int
    public var nom: String { ThemesPuzzles.noms[id] ?? id }
}

public actor BasePuzzles {
    private let base: LecteurSQLite
    public init(url: URL) throws { base = try LecteurSQLite(url) }

    private static let colonnes = "p.n, p.id, p.fen, p.coups, p.classement"
    private static func puzzle(_ l: LecteurSQLite.Ligne) -> Puzzle {
        Puzzle(numero: l.entier(0), id: l.texte(1), fen: l.texte(2), coups: l.texte(3).split(separator: " ").compactMap { Coup(uci: $0) }, classement: l.entier(4))
    }
    public func nombre() throws -> Int { try base.lire("SELECT count(*) FROM puzzles") { $0.entier(0) }[0] }
    public func puzzle(id: String) throws -> Puzzle? {
        try base.lire("SELECT \(Self.colonnes) FROM puzzles p WHERE id = ?", [.texte(id)], Self.puzzle).first
    }
    public func puzzle(numero: Int) throws -> Puzzle? {
        try base.lire("SELECT \(Self.colonnes) FROM puzzles p WHERE n = ?", [.entier(numero)], Self.puzzle).first
    }
    /// Thèmes proposés, du plus au moins fourni.
    public func themes() throws -> [ThemePuzzle] {
        try base.lire("SELECT nom, nombre FROM themes ORDER BY nombre DESC") { ThemePuzzle(id: $0.texte(0), nombre: $0.entier(1)) }
            .filter { ThemesPuzzles.noms[$0.id] != nil }
    }
    public func themes(de p: Puzzle) throws -> [String] {
        try base.lire("SELECT h.nom FROM puzzle_themes t JOIN themes h ON h.n = t.theme WHERE t.puzzle = ?", [.entier(p.numero)]) { $0.texte(0) }
    }
    /// Un puzzle au hasard, proche du classement voulu ; l'intervalle s'élargit jusqu'à en trouver un.
    public func tirer(autour classement: Int, theme: String? = nil, exclus: Set<String> = []) throws -> Puzzle? {
        var ecart = 60
        while ecart <= 3000 {
            var sql = "SELECT \(Self.colonnes) FROM puzzles p"
            var v: [LecteurSQLite.Valeur] = []
            if let theme {
                sql += " JOIN puzzle_themes t ON t.puzzle = p.n WHERE t.theme = (SELECT n FROM themes WHERE nom = ?) AND"
                v.append(.texte(theme))
            } else { sql += " WHERE" }
            sql += " p.classement BETWEEN ? AND ? ORDER BY random() LIMIT 40"
            v += [.entier(classement - ecart), .entier(classement + ecart)]
            let l = try base.lire(sql, v, Self.puzzle)
            if let p = l.first(where: { !exclus.contains($0.id) }) { return p }
            ecart *= 2
        }
        return nil
    }
    /// Puzzle du jour : le même toute la journée, de difficulté moyenne.
    public func duJour(_ jour: Int) throws -> Puzzle? {
        let n = try base.lire("SELECT count(*) FROM puzzles WHERE classement BETWEEN 1300 AND 1800") { $0.entier(0) }[0]
        guard n > 0 else { return nil }
        // Pas premier avec n dans l'immense majorité des cas : parcourt la base sans répétition proche.
        let rang = ((jour &* 7919) % n + n) % n
        return try base.lire("SELECT \(Self.colonnes) FROM puzzles p WHERE classement BETWEEN 1300 AND 1800 ORDER BY n LIMIT 1 OFFSET ?", [.entier(rang)], Self.puzzle).first
    }
}

public struct NomOuverture: Sendable, Hashable, Codable {
    public var eco: String
    public var nom: String
}

public actor BaseOuvertures {
    private let base: LecteurSQLite
    public init(url: URL) throws { base = try LecteurSQLite(url) }

    /// EPD : placement, trait, roques et prise en passant (seulement si elle est possible).
    static func epd(_ p: Position) -> String {
        p.fen.split(separator: " ").prefix(4).joined(separator: " ")
    }
    public func nom(_ p: Position) throws -> NomOuverture? {
        try base.lire("SELECT eco, nom FROM ouvertures WHERE epd = ?", [.texte(Self.epd(p))]) { NomOuverture(eco: $0.texte(0), nom: $0.texte(1)) }.first
    }
    /// Dernière position connue de la partie, et son rang en demi-coups.
    public func reconnaitre(_ g: Partie) throws -> (ouverture: NomOuverture, demiCoups: Int)? {
        guard g.depart == .initiale else { return nil }
        for i in stride(from: min(g.positions.count - 1, 40), to: 0, by: -1) {
            if let n = try nom(g.positions[i]) { return (n, i) }
        }
        return nil
    }
}

public enum ThemesPuzzles {
    /// Thèmes Lichess affichés, avec leur nom français.
    public static let noms: [String: String] = [
        "fork": "Fourchette", "pin": "Clouage", "skewer": "Enfilade", "discoveredAttack": "Attaque à la découverte", "discoveredCheck": "Échec à la découverte", "doubleCheck": "Échec double",
        "deflection": "Déviation", "attraction": "Attraction", "interference": "Interférence", "intermezzo": "Coup intermédiaire", "capturingDefender": "Éliminer le défenseur", "clearance": "Dégagement",
        "hangingPiece": "Pièce en prise", "trappedPiece": "Pièce enfermée", "sacrifice": "Sacrifice", "xRayAttack": "Rayon X", "zugzwang": "Zugzwang", "quietMove": "Coup calme", "defensiveMove": "Coup défensif",
        "mateIn1": "Mat en 1", "mateIn2": "Mat en 2", "mateIn3": "Mat en 3", "mateIn4": "Mat en 4", "mateIn5": "Mat en 5 et plus", "backRankMate": "Mat du couloir", "smotheredMate": "Mat à l'étouffée",
        "anastasiaMate": "Mat d'Anastasie", "arabianMate": "Mat arabe", "bodenMate": "Mat de Boden", "doubleBishopMate": "Mat des deux fous", "hookMate": "Mat du crochet", "dovetailMate": "Mat en queue d'aronde",
        "swallowstailMate": "Mat en queue d'hirondelle", "epauletteMate": "Mat des épaulettes", "operaMate": "Mat de l'Opéra", "morphysMate": "Mat de Morphy", "pillsburysMate": "Mat de Pillsbury",
        "kingsideAttack": "Attaque à l'aile roi", "queensideAttack": "Attaque à l'aile dame", "attackingF2F7": "Attaque de f2 ou f7", "exposedKing": "Roi exposé", "advancedPawn": "Pion avancé", "promotion": "Promotion",
        "underPromotion": "Sous-promotion", "enPassant": "Prise en passant", "opening": "Ouverture", "middlegame": "Milieu de jeu", "endgame": "Finale", "pawnEndgame": "Finale de pions", "rookEndgame": "Finale de tours",
        "bishopEndgame": "Finale de fous", "knightEndgame": "Finale de cavaliers", "queenEndgame": "Finale de dames", "queenRookEndgame": "Finale de dames et tours",
    ]
    public struct Groupe: Sendable, Identifiable { public var id: String { nom }; public var nom: String; public var themes: [String] }
    public static let groupes: [Groupe] = [
        .init(nom: "Motifs tactiques", themes: ["fork", "pin", "skewer", "discoveredAttack", "discoveredCheck", "doubleCheck", "deflection", "attraction", "interference", "intermezzo", "capturingDefender", "clearance", "hangingPiece", "trappedPiece", "sacrifice", "xRayAttack", "zugzwang", "quietMove", "defensiveMove"]),
        .init(nom: "Mats", themes: ["mateIn1", "mateIn2", "mateIn3", "mateIn4", "mateIn5", "backRankMate", "smotheredMate", "anastasiaMate", "arabianMate", "bodenMate", "doubleBishopMate", "hookMate", "dovetailMate", "swallowstailMate", "epauletteMate", "operaMate", "morphysMate", "pillsburysMate"]),
        .init(nom: "Attaque et pions", themes: ["kingsideAttack", "queensideAttack", "attackingF2F7", "exposedKing", "advancedPawn", "promotion", "underPromotion", "enPassant"]),
        .init(nom: "Phases et finales", themes: ["opening", "middlegame", "endgame", "pawnEndgame", "rookEndgame", "bishopEndgame", "knightEndgame", "queenEndgame", "queenRookEndgame"]),
    ]
    /// Motifs suivis dans les statistiques et leur leçon.
    public static let lecons: [String: String] = [
        "fork": "fourchette", "pin": "clouage", "skewer": "enfilade", "discoveredAttack": "decouverte", "discoveredCheck": "decouverte", "doubleCheck": "echec-double", "deflection": "deviation", "attraction": "attraction",
        "intermezzo": "intermediaire", "hangingPiece": "non-defendues", "backRankMate": "couloir", "smotheredMate": "etouffe", "defensiveMove": "defense", "quietMove": "candidats", "zugzwang": "zugzwang", "sacrifice": "sacrifice-h7",
        "advancedPawn": "pion-passe", "promotion": "pion-passe", "pawnEndgame": "opposition", "rookEndgame": "philidor", "bishopEndgame": "fous-opposes", "attackingF2F7": "berger", "kingsideAttack": "affaiblir-roque", "exposedKing": "roi-centre",
        "mateIn1": "mat", "mateIn2": "calcul", "mateIn3": "calcul-long", "capturingDefender": "surcharge",
    ]
    /// Correspondance entre les motifs du coach et les thèmes de puzzles.
    public static let depuisMotif: [String: String] = [
        "mat": "mateIn2", "couloir": "backRankMate", "pieceEnPrise": "hangingPiece", "fourchette": "fork", "clouage": "pin", "enfilade": "skewer", "decouverte": "discoveredAttack",
        "echecDouble": "doubleCheck", "promotion": "promotion", "pionPasse": "advancedPawn", "roiExpose": "exposedKing", "piecePiegee": "trappedPiece",
    ]
}
