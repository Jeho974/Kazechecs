import Foundation

/// Arbre de coups : ligne principale, variantes et commentaires.
public struct ArbrePartie: Sendable, Equatable {
    public struct Noeud: Sendable, Equatable, Identifiable {
        public let id: Int
        public var parent: Int?
        /// Coup ayant mené à cette position (`nil` pour la racine).
        public var coup: Coup?
        public var position: Position
        public var enfants: [Int] = []
        public var commentaire = ""
        public var nags: [Int] = []
    }

    public private(set) var noeuds: [Noeud]
    public var entetes: [String: String] = [:]
    public var resultat: Resultat = .enCours

    public init(depart: Position = .initiale) { noeuds = [Noeud(id: 0, position: depart)] }
    public init(_ partie: Partie) {
        self.init(depart: partie.depart)
        var n = 0
        for c in partie.coups { n = ajouter(c, apres: n) ?? n }
    }

    public var racine: Noeud { noeuds[0] }
    public subscript(_ id: Int) -> Noeud { noeuds[id] }

    /// Ajoute un coup légal (ou retrouve l'enfant existant) et renvoie son identifiant.
    @discardableResult public mutating func ajouter(_ c: Coup, apres id: Int) -> Int? {
        if let e = noeuds[id].enfants.first(where: { noeuds[$0].coup == c }) { return e }
        guard let p = noeuds[id].position.jouer(c) else { return nil }
        let n = Noeud(id: noeuds.count, parent: id, coup: c, position: p)
        noeuds.append(n)
        noeuds[id].enfants.append(n.id)
        return n.id
    }
    public mutating func commenter(_ id: Int, _ t: String) { noeuds[id].commentaire = t }
    public mutating func annoter(_ id: Int, _ nags: [Int]) { noeuds[id].nags = nags }

    /// Détache la branche qui commence à ce nœud.
    public mutating func supprimer(_ id: Int) {
        guard let p = noeuds[id].parent else { return }
        noeuds[p].enfants.removeAll { $0 == id }
    }
    /// Fait de la branche contenant ce nœud la ligne principale.
    public mutating func promouvoir(_ id: Int) {
        var n = id
        while let p = noeuds[n].parent {
            if let i = noeuds[p].enfants.firstIndex(of: n), i > 0 {
                noeuds[p].enfants.remove(at: i); noeuds[p].enfants.insert(n, at: 0)
            }
            n = p
        }
    }

    public func chemin(jusqua id: Int) -> [Int] {
        var l = [id], n = id
        while let p = noeuds[n].parent { l.append(p); n = p }
        return l.reversed()
    }
    public func suivant(_ id: Int) -> Int? { noeuds[id].enfants.first }
    public func ligne(depuis id: Int = 0) -> [Int] {
        var l: [Int] = [], n = id
        while let e = noeuds[n].enfants.first { l.append(e); n = e }
        return l
    }
    public var lignePrincipale: [Coup] { ligne().compactMap { noeuds[$0].coup } }
    /// Ligne principale sous forme de partie linéaire.
    public var partie: Partie {
        var p = Partie(depart: racine.position)
        for c in lignePrincipale { p.jouer(c) }
        return p
    }

    // MARK: Export

    private static let ordreEntetes = ["Event", "Site", "Date", "Round", "White", "Black", "Result"]

    public func pgn(style: StyleNotation = .internationale) -> String {
        var e = entetes
        for k in Self.ordreEntetes where e[k] == nil { e[k] = k == "Date" ? "????.??.??" : "?" }
        e["Result"] = resultat.rawValue
        if racine.position != .initiale { e["SetUp"] = "1"; e["FEN"] = racine.position.fen }
        var s = ""
        func ligneEntete(_ k: String) -> String {
            let v = (e[k] ?? "?").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            return "[\(k) \"\(v)\"]\n"
        }
        for k in Self.ordreEntetes { s += ligneEntete(k) }
        for k in e.keys.sorted() where !Self.ordreEntetes.contains(k) { s += ligneEntete(k) }
        var mots: [String] = []
        if !racine.commentaire.isEmpty { mots.append(commentaireSur(racine.commentaire)) }
        ecrire(0, numero: true, style, &mots)
        mots.append(resultat.rawValue)
        s += "\n"
        var longueur = 0
        for m in mots.flatMap({ $0.split(separator: " ") }) {
            if longueur > 0, longueur + m.count + 1 > 80 { s += "\n"; longueur = 0 }
            if longueur > 0 { s += " "; longueur += 1 }
            s += m; longueur += m.count
        }
        return s + "\n"
    }
    private func commentaireSur(_ t: String) -> String {
        "{" + t.replacingOccurrences(of: "}", with: ")").replacingOccurrences(of: "{", with: "(") + "}"
    }
    private func motCoup(_ id: Int, numero: Bool, _ style: StyleNotation, _ m: inout [String]) -> Bool {
        let n = noeuds[id], p = noeuds[n.parent!].position
        var t = Notation.san(n.coup!, dans: p, style: style)
        if p.trait == .blanc { t = "\(p.numeroCoup). " + t } else if numero { t = "\(p.numeroCoup)... " + t }
        m.append(t)
        for g in n.nags { m.append("$\(g)") }
        if !n.commentaire.isEmpty { m.append(commentaireSur(n.commentaire)) }
        return !n.commentaire.isEmpty
    }
    private func ecrire(_ depart: Int, numero: Bool, _ style: StyleNotation, _ m: inout [String]) {
        var id = depart, num = numero
        while let premier = noeuds[id].enfants.first {
            num = motCoup(premier, numero: num, style, &m)
            for v in noeuds[id].enfants.dropFirst() {
                m.append("(")
                let q = motCoup(v, numero: true, style, &m)
                ecrire(v, numero: q, style, &m)
                m.append(")")
                num = true
            }
            id = premier
        }
    }
}

public enum ErreurPGN: Error, LocalizedError, Equatable {
    case vide, coupIllegal(String, Int), fenInvalide, variantesMalFermees
    public var errorDescription: String? {
        switch self {
        case .vide: "Aucune partie trouvée dans ce texte."
        case .coupIllegal(let c, let n): "Coup illisible ou illégal : « \(c) », au coup \((n + 1) / 2)."
        case .fenInvalide: "La position de départ (FEN) du PGN est invalide."
        case .variantesMalFermees: "Les parenthèses des variantes ne sont pas équilibrées."
        }
    }
}

public enum LecteurPGN {
    /// Découpe un texte contenant une ou plusieurs parties.
    public static func decouper(_ texte: String) -> [String] {
        var parties: [String] = [], courant: [Substring] = [], coupsVus = false, accolades = 0
        for l in texte.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").replacingOccurrences(of: "\u{FEFF}", with: "").split(separator: "\n", omittingEmptySubsequences: false) {
            if accolades == 0, l.hasPrefix("["), coupsVus {
                parties.append(courant.joined(separator: "\n")); courant = []; coupsVus = false
            }
            courant.append(l)
            if accolades == 0, l.hasPrefix("[") { continue }
            if !l.allSatisfy(\.isWhitespace) { coupsVus = true }
            for ch in l { if ch == "{" { accolades = 1 } else if ch == "}" { accolades = 0 } }
        }
        if coupsVus || courant.contains(where: { $0.hasPrefix("[") }) { parties.append(courant.joined(separator: "\n")) }
        return parties
    }

    /// Texte d'un fichier PGN, quel que soit son encodage : UTF-8, UTF-16 ou Windows.
    public static func texte(_ d: Data) -> String {
        if d.starts(with: [0xFF, 0xFE]) || d.starts(with: [0xFE, 0xFF]), let s = String(data: d, encoding: .utf16) { return s }
        return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .windowsCP1252) ?? String(data: d, encoding: .isoLatin1) ?? ""
    }

    /// Lit une partie ; essaie la notation internationale puis la française.
    /// Sans les variantes, seule la ligne principale est lue : une variante fautive ne fait pas perdre la partie.
    public static func lire(_ texte: String, variantes: Bool = true) throws -> ArbrePartie {
        do { return try lire(texte, style: .internationale, variantes: variantes) } catch let e as ErreurPGN {
            guard case .coupIllegal = e, let a = try? lire(texte, style: .francaise, variantes: variantes) else { throw e }
            return a
        }
    }

    public static func lire(_ texte: String, style: StyleNotation, variantes: Bool = true) throws -> ArbrePartie {
        let t = Array(texte.replacingOccurrences(of: "\u{FEFF}", with: ""))
        var i = 0
        var entetes: [String: String] = [:]
        var arbre: ArbrePartie?
        var courant = 0, demiCoups = 0
        var pile: [Int] = []
        var avant: String?      // commentaire placé avant le premier coup d'une variante
        var resultat: Resultat?

        func demarrer() throws -> ArbrePartie {
            if let a = arbre { return a }
            var p = Position.initiale
            if let f = entetes["FEN"] { guard let q = try? Position(fen: f) else { throw ErreurPGN.fenInvalide }; p = q }
            var a = ArbrePartie(depart: p); a.entetes = entetes
            return a
        }
        func jusqua(_ fin: Character) -> String {
            var s = ""
            while i < t.count, t[i] != fin { s.append(t[i]); i += 1 }
            i += 1
            return s
        }
        lecture: while i < t.count {
            let ch = t[i]
            if ch.isWhitespace { i += 1; continue }
            switch ch {
            case "[" where arbre == nil:
                i += 1
                var cle = ""
                while i < t.count, !t[i].isWhitespace, t[i] != "\"", t[i] != "]" { cle.append(t[i]); i += 1 }
                while i < t.count, t[i] != "\"", t[i] != "]" { i += 1 }
                var v = ""
                if i < t.count, t[i] == "\"" {
                    i += 1
                    while i < t.count, t[i] != "\"" {
                        if t[i] == "\\", i + 1 < t.count { i += 1 }
                        v.append(t[i]); i += 1
                    }
                }
                while i < t.count, t[i] != "]" { i += 1 }
                i += 1
                entetes[cle] = v
            case "{":
                i += 1
                let c = jusqua("}").split(whereSeparator: \.isWhitespace).joined(separator: " ")
                if arbre == nil { arbre = try demarrer() }
                if c.isEmpty { break }
                if pile.last == courant { avant = c; break }
                let ancien = arbre![courant].commentaire
                arbre!.commenter(courant, ancien.isEmpty ? c : ancien + " " + c)
            case ";":
                _ = jusqua("\n")
            case "%" where i == 0 || t[i - 1] == "\n":
                _ = jusqua("\n")
            case "(" where !variantes:
                var niveau = 0
                repeat {
                    switch t[i] {
                    case "(": niveau += 1; i += 1
                    case ")": niveau -= 1; i += 1
                    case "{": _ = jusqua("}")
                    case ";": _ = jusqua("\n")
                    default: i += 1
                    }
                } while niveau > 0 && i < t.count
                if niveau > 0 { throw ErreurPGN.variantesMalFermees }
            case "(":
                i += 1
                guard arbre != nil, let parent = arbre![courant].parent else { throw ErreurPGN.variantesMalFermees }
                // `retour` = nœud à retrouver après la variante ; la variante part de son parent.
                pile.append(courant); pile.append(parent)
                courant = parent
            case ")":
                i += 1
                guard pile.count >= 2 else { throw ErreurPGN.variantesMalFermees }
                pile.removeLast()
                courant = pile.removeLast()
                avant = nil
            case "$":
                i += 1
                var n = ""
                while i < t.count, t[i].isNumber { n.append(t[i]); i += 1 }
                if let g = Int(n), arbre != nil, courant != 0 { arbre!.annoter(courant, arbre![courant].nags + [g]) }
            default:
                var m = ""
                while i < t.count, !t[i].isWhitespace, !"{}()[];$".contains(t[i]) { m.append(t[i]); i += 1 }
                if m.isEmpty { i += 1; continue }
                if let r = Resultat(rawValue: m) { resultat = r; if pile.isEmpty { break lecture }; continue }
                if m == "½-½" { resultat = .nulle; break lecture }
                // Numéros : « 12. », « 12... », « 12.e4 », « 12…e5 »
                if m.first!.isNumber, !m.hasPrefix("0-0") {
                    m = String(m.drop { $0.isNumber || $0 == "." || $0 == "…" })
                } else { m = String(m.drop { $0 == "." || $0 == "…" }) }
                if m.isEmpty { continue }
                if arbre == nil { arbre = try demarrer() }
                if let g = ["!": 1, "?": 2, "!!": 3, "??": 4, "!?": 5, "?!": 6][m] { arbre!.annoter(courant, arbre![courant].nags + [g]); continue }
                demiCoups += 1
                guard let c = Notation.lire(m, dans: arbre![courant].position, style: style),
                      let n = arbre!.ajouter(c, apres: courant) else { throw ErreurPGN.coupIllegal(m, demiCoups) }
                courant = n
                if let a = avant { arbre!.commenter(n, a); avant = nil }
                let suffixe = String(m.reversed().prefix { "!?".contains($0) }.reversed())
                if let g = ["!": 1, "?": 2, "!!": 3, "??": 4, "!?": 5, "?!": 6][suffixe] { arbre!.annoter(n, arbre![n].nags + [g]) }
            }
        }
        guard pile.isEmpty else { throw ErreurPGN.variantesMalFermees }
        guard arbre != nil || !entetes.isEmpty else { throw ErreurPGN.vide }
        var a = try demarrer()
        a.resultat = resultat ?? entetes["Result"].flatMap(Resultat.init(rawValue:)) ?? .enCours
        return a
    }
}
