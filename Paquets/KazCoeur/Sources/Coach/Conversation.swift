import Foundation
import Moteurs
import ReglesEchecs

/// Ce que l'app sait du joueur, tiré de sa progression réelle.
public struct ProfilResume: Sendable {
    public struct ScoreOuverture: Sendable, Hashable {
        public var nom: String, parties: Int, taux: Double
        public init(nom: String, parties: Int, taux: Double) { self.nom = nom; self.parties = parties; self.taux = taux }
    }
    public var habitudes: [Habitude]
    public var competences: [ScoreCompetence]
    /// Étapes de la séance conseillée aujourd'hui.
    public var seance: [String]
    public var ouvertures: [ScoreOuverture]
    /// Ouvertures du catalogue adaptées au niveau.
    public var conseillees: [String]
    public init(habitudes: [Habitude] = [], competences: [ScoreCompetence] = [], seance: [String] = [], ouvertures: [ScoreOuverture] = [], conseillees: [String] = []) {
        self.habitudes = habitudes; self.competences = competences; self.seance = seance; self.ouvertures = ouvertures; self.conseillees = conseillees
    }
}

public struct ContexteConversation: Sendable {
    public var position: Position
    public var camp: Couleur
    public var niveau: NiveauExplication
    public var style: StyleNotation
    /// Dernière faute du joueur sur laquelle porte « ce coup ».
    public var faute: CoupAnalyse?
    public var erreurs: [ErreurReconnue]
    public var profil: ProfilResume
    public var glossaire: [String: String]
    public init(position: Position, camp: Couleur? = nil, niveau: NiveauExplication = .intermediaire, style: StyleNotation = .francaise, faute: CoupAnalyse? = nil, erreurs: [ErreurReconnue] = [], profil: ProfilResume = .init(), glossaire: [String: String] = [:]) {
        self.position = position; self.camp = camp ?? position.trait; self.niveau = niveau; self.style = style; self.faute = faute; self.erreurs = erreurs; self.profil = profil; self.glossaire = glossaire
    }
}

/// Résultats de Stockfish nécessaires à la réponse, tous vérifiés avant d'être cités.
public struct FaitsMoteur: Sendable {
    /// Meilleures lignes de la position, vues par le camp au trait.
    public var lignes: [LigneAnalyse]
    /// Recherche après le coup demandé, vue par l'adversaire.
    public var apres: LigneAnalyse?
    public init(lignes: [LigneAnalyse] = [], apres: LigneAnalyse? = nil) { self.lignes = lignes; self.apres = apres }
}

public struct ReponseConversation: Sendable, Hashable {
    public enum Source: Sendable, Hashable, Codable {
        case regles, stockfish(profondeur: Int), bilan, progression, glossaire, limite
        public var nom: String {
            switch self {
            case .regles: "Vérifié par les règles"
            case .stockfish(let p): "Stockfish, profondeur \(p)"
            case .bilan: "Bilan de ta partie, par Stockfish"
            case .progression: "D'après tes parties et tes exercices"
            case .glossaire: "Glossaire"
            case .limite: "Limite du coach"
            }
        }
    }
    public enum Action: Sendable, Hashable, Codable { case pratiquer(theme: String), finales, seance, profil, ouvertures, reviser(Coup) }
    public var texte: String
    /// Suite de la réponse, montrée à la demande.
    public var detail: String?
    public var source: Source
    public var depart: Position
    /// Variante jouable coup par coup depuis `depart`.
    public var variante: [Coup] = []
    public var fleches: [Coup] = []
    public var cases: [Case] = []
    public var actions: [Action] = []
    /// Questions qui prolongent naturellement la réponse.
    public var suites: [String] = []
    public init(texte: String, detail: String? = nil, source: Source, depart: Position, variante: [Coup] = [], fleches: [Coup] = [], cases: [Case] = [], actions: [Action] = [], suites: [String] = []) {
        self.texte = texte; self.detail = detail; self.source = source; self.depart = depart; self.variante = variante; self.fleches = fleches; self.cases = cases; self.actions = actions; self.suites = suites
    }
}

/// Relecture d'une réponse gardée : la position et chaque coup repassent par les règles.
extension ReponseConversation: Codable {
    private enum Cle: String, CodingKey { case texte, detail, source, fen, variante, fleches, cases, actions }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Cle.self)
        try c.encode(texte, forKey: .texte); try c.encodeIfPresent(detail, forKey: .detail); try c.encode(source, forKey: .source); try c.encode(depart.fen, forKey: .fen)
        try c.encode(variante, forKey: .variante); try c.encode(fleches, forKey: .fleches); try c.encode(cases, forKey: .cases); try c.encode(actions, forKey: .actions)
    }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Cle.self)
        let p = try Position(fen: c.decode(String.self, forKey: .fen))
        var suite: [Coup] = [], q = p
        for k in try c.decode([Coup].self, forKey: .variante) { guard q.estLegal(k) else { break }; suite.append(k); q = q.apres(k) }
        let actions = try c.decode([Action].self, forKey: .actions).filter { if case .reviser(let k) = $0 { p.estLegal(k) } else { true } }
        try self.init(texte: c.decode(String.self, forKey: .texte), detail: c.decodeIfPresent(String.self, forKey: .detail), source: c.decode(Source.self, forKey: .source), depart: p,
                      variante: suite, fleches: c.decode([Coup].self, forKey: .fleches), cases: c.decode([Case].self, forKey: .cases), actions: actions)
    }
}

/// Coach conversationnel : chaque réponse est composée de faits établis par les règles, par Stockfish ou par la progression du joueur.
public enum Conversation {
    public enum Besoin: Sendable, Hashable { case rien, lignes, lignesEt(Coup) }

    public static func suggestions(_ x: ContexteConversation) -> [String] {
        var l: [String] = []
        if x.faute != nil { l += ["Pourquoi ce coup est-il mauvais ?"] }
        if !x.position.coupsLegaux().isEmpty {
            l += ["Quelle est la menace adverse ?", "Que dois-je jouer ?", "Quel est mon meilleur plan ?", "Qui est mieux ?"]
            l.append(PhaseJeu.de(x.position) == .finale ? "Comment gagner cette finale ?" : "Comment protéger mon roi ?")
        }
        return l + ["Quels sont mes défauts ?", "Que dois-je travailler aujourd'hui ?", "Quelle ouverture me convient ?"]
    }

    /// Analyse à demander à Stockfish avant de répondre.
    public static func besoin(_ d: Demande, _ x: ContexteConversation) -> Besoin {
        let p = x.position
        guard !p.coupsLegaux().isEmpty else { return .rien }
        switch d.intention {
        case .jouer, .recommande, .plan, .finale, .evaluation, .roi: return .lignes
        case .coup: return d.coup.map { .lignesEt($0) } ?? .lignes
        case .prendre: return p.trait == x.camp ? cible(d, x).flatMap { k in prises(k, p).first }.map { .lignesEt($0) } ?? .rien : .rien
        case .mauvais: return x.faute == nil ? d.coup.map { .lignesEt($0) } ?? .rien : .rien
        case .menace, .defauts, .ouverture, .travailler, .definition, .inconnue: return .rien
        }
    }

    public static func repondre(_ d: Demande, _ x: ContexteConversation, faits brut: FaitsMoteur = .init()) -> ReponseConversation {
        let p = x.position
        // Une ligne dont le premier coup serait illégal ici est écartée.
        var f = brut; f.lignes.removeAll { $0.coups.first.map { !p.estLegal($0) } ?? true }
        if p.coupsLegaux().isEmpty, [.jouer, .recommande, .plan, .finale, .evaluation, .roi, .coup, .prendre, .menace].contains(d.intention) {
            return .init(texte: p.echec ? "La partie est finie : \(p.trait == .blanc ? "les Blancs sont mats" : "les Noirs sont mats")." : "La partie est nulle par pat : aucun coup légal, et pas d'échec.", source: .regles, depart: p)
        }
        switch d.intention {
        case .mauvais: return mauvais(d, x, f)
        case .prendre: return prendre(d, x, f)
        case .menace: return menace(x)
        case .jouer, .recommande: return jouer(x, f, pourquoi: d.intention == .recommande)
        case .coup: return d.coup.map { coup($0, x, f) } ?? limite(x)
        case .evaluation: return evaluation(x, f)
        case .roi: return roi(x, f)
        case .plan, .finale: return plan(x, f, finale: d.intention == .finale)
        case .defauts: return defauts(x)
        case .ouverture: return ouverture(x)
        case .travailler: return travailler(x)
        case .definition: return d.terme.flatMap { t in x.glossaire[t].map { .init(texte: "\(t) : \($0)", source: .glossaire, depart: p) } } ?? limite(x)
        case .inconnue: return limite(x)
        }
    }

    // MARK: Outils

    private static func san(_ c: Coup, _ p: Position, _ x: ContexteConversation) -> String { Notation.san(c, dans: p, style: x.style) }
    private static func legale(_ l: [Coup], depuis p: Position) -> [Coup] {
        var q = p, r: [Coup] = []
        for c in l { guard q.estLegal(c) else { break }; r.append(c); q = q.apres(c) }
        return r
    }
    private static func source(_ f: FaitsMoteur) -> ReponseConversation.Source { f.lignes.first.map { .stockfish(profondeur: $0.profondeur) } ?? .limite }
    private static func sansMoteur(_ x: ContexteConversation) -> ReponseConversation {
        .init(texte: "Il me faut l'analyse de Stockfish pour répondre, et elle n'est pas disponible. Réessaie dans un instant.", source: .limite, depart: x.position)
    }
    private static func limite(_ x: ContexteConversation) -> ReponseConversation {
        .init(texte: "Je ne sais pas répondre à cette question. Je peux parler de la position affichée, d'un coup précis, d'un terme d'échecs ou de tes progrès.", source: .limite, depart: x.position, suites: Array(suggestions(x).prefix(4)))
    }
    private static func force(_ e: Evaluation) -> String {
        if let m = e.mat { return m > 0 ? "peuvent forcer le mat en \(Phrase.coups(m))" : "vont se faire mater en \(Phrase.coups(-m))" }
        switch e.probabiliteDeGain {
        case 0.9...: return "sont gagnants"
        case 0.75...: return "sont nettement mieux"
        case 0.65...: return "sont mieux"
        case 0.55...: return "ont un léger avantage"
        default: return "sont à égalité"
        }
    }
    private static func nomCamp(_ c: Couleur) -> String { c == .blanc ? "les Blancs" : "les Noirs" }
    /// Raisons vérifiées d'un bon coup.
    private static func raisons(_ l: LigneAnalyse, _ p: Position) -> [String] {
        guard let b = l.coups.first else { return [] }
        let e = Explication(permet: nil, aVoir: Explicateur.decrire(b, suite: l.coups, dans: p, evaluation: l.evaluation).map { $0.texte + "." }, motifs: [])
        let a = CoupAnalyse(indice: 0, position: p, coup: b, avant: l.evaluation, apres: l.evaluation, meilleure: l.coups, refutation: [], perte: 0, qualite: .meilleur, phase: PhaseJeu.de(p), humainJoue: nil, humainMeilleur: nil)
        return Explicateur.atouts(b, a, e)
    }
    private static func theme(_ c: Coup, _ l: LigneAnalyse, _ p: Position) -> String? { Explicateur.decrire(c, suite: l.coups, dans: p, evaluation: l.evaluation)?.motif.theme }

    // MARK: Position

    private static func jouer(_ x: ContexteConversation, _ f: FaitsMoteur, pourquoi: Bool) -> ReponseConversation {
        let p = x.position
        guard let premiere = f.lignes.first else { return sansMoteur(x) }
        // À valeur presque égale, le coup dont la raison est connue s'explique mieux.
        let proches = f.lignes.filter { Classement.perte(avant: premiere.evaluation, apres: $0.evaluation) < Classement.excellent }
        let l = proches.first { !raisons($0, p).isEmpty } ?? premiere, b = l.coups[0], s = san(b, p, x), v = Array(legale(l.coups, depuis: p).prefix(8))
        // Les raisons s'adressent à celui qui joue : pour l'adversaire, « ton roi » devient « son roi ».
        let r = p.trait == x.camp ? raisons(l, p) : raisons(l, p).map { $0.replacingOccurrences(of: "ton roi", with: "son roi").replacingOccurrences(of: "ta tour", with: "sa tour") }
        let mat = p.apres(b).estMat, moi = p.trait == x.camp
        if mat { return .init(texte: moi ? "\(s) : c'est mat !" : "C'est à l'adversaire de jouer, et \(s) donne mat.", source: source(f), depart: p, variante: [b], fleches: [b], actions: moi ? [.reviser(b)] : []) }
        let premier = l.rang == premiere.rang
        var t = moi ? "\(premier ? "Le meilleur coup" : "L'un des meilleurs coups") est \(s)." : "C'est à l'adversaire de jouer. \(premier ? "Son meilleur coup" : "L'un de ses meilleurs coups") est \(s)."
        if let u = r.first { if u.hasPrefix(s + " ") { t.removeLast(); t += ", qui\(u.dropFirst(s.count))" } else { t += " \(u)" } }
        else { t += pourquoi ? " Aucun motif simple ne l'explique : il améliore la position un peu plus que les autres." : " Il améliore la position un peu plus que les autres." }
        var d = Array(r.dropFirst())
        // Deux coups presque équivalents : le dire évite de faire croire à un coup unique.
        let voisins = proches.compactMap(\.coups.first).filter { $0 != b }
        if !voisins.isEmpty { d.append("Presque aussi \(voisins.count == 1 ? "bon" : "bons") : \(Phrase.liste(voisins.map { san($0, p, x) })).") }
        d.append("Suite prévue : \(Notation.suite(v, depuis: p, style: x.style)).")
        if x.niveau == .avance { d.append("Évaluation, vue des Blancs : \(l.evaluation.pourBlancs(trait: p.trait).texte).") }
        var a: [ReponseConversation.Action] = p.trait == x.camp ? [.reviser(b)] : []
        if let m = theme(b, l, p) { a.insert(.pratiquer(theme: m), at: 0) }
        return .init(texte: t, detail: d.joined(separator: " "), source: source(f), depart: p, variante: v, fleches: [b], actions: a, suites: ["Quel est mon meilleur plan ?", "Quelle est la menace adverse ?"])
    }

    private static func coup(_ c: Coup, _ x: ContexteConversation, _ f: FaitsMoteur) -> ReponseConversation {
        let p = x.position, s = san(c, p, x), q = p.apres(c)
        if q.estMat { return .init(texte: "\(s) donne mat. Joue-le !", source: .regles, depart: p, variante: [c], fleches: [c]) }
        if q.estPat { return .init(texte: "\(s) met l'adversaire pat : la partie serait nulle.", source: .regles, depart: p, variante: [c], fleches: [c]) }
        guard let l = f.lignes.first, let b = l.coups.first, let r = f.apres else { return sansMoteur(x) }
        let suite = legale(r.coups, depuis: q), v = [c] + suite.prefix(7)
        let apres = r.evaluation.inverse, perte = b == c ? 0 : Classement.perte(avant: l.evaluation, apres: apres)
        if let m = l.evaluation.mat, m > 0, m <= 5, b != c, r.evaluation.mat == nil {
            return .init(texte: "\(s) laisse passer un mat\(m == 1 ? "" : " en \(m) coups") : \(san(b, p, x)).", detail: "Suite du mat : \(Notation.suite(legale(l.coups, depuis: p), depuis: p, style: x.style)).", source: source(f), depart: p, variante: legale(l.coups, depuis: p), fleches: [b], actions: [.reviser(b)])
        }
        if b == c || perte < Classement.excellent {
            let u = raisons(l, p).first ?? "Il améliore la position."
            return .init(texte: b == c ? (u.hasPrefix(s + " ") ? "\(s) est le meilleur coup : il\(u.dropFirst(s.count))" : "\(s) est le meilleur coup. \(u)") : "\(s) est un bon coup, presque égal au meilleur, \(san(b, p, x)).",
                         detail: "Suite prévue : \(Notation.suite(v, depuis: p, style: x.style)).", source: source(f), depart: p, variante: v, fleches: [c])
        }
        let a = CoupAnalyse(indice: 0, position: p, coup: c, avant: l.evaluation, apres: apres, meilleure: legale(l.coups, depuis: p), refutation: suite, perte: perte, qualite: perte < Classement.imprecision ? .imprecision : perte < Classement.erreur ? .erreur : .gaffe, phase: PhaseJeu.de(p), humainJoue: nil, humainMeilleur: nil)
        let e = Explicateur.expliquer(a)
        let verdict = perte < Classement.bon ? "\(s) est jouable" : perte < Classement.imprecision ? "\(s) est imprécis" : perte < Classement.erreur ? "\(s) est une erreur" : "\(s) est une gaffe"
        var t = "\(verdict) : environ \(Int(perte.rounded())) % de chances de gagner en moins."
        if let m = e.permet { t += " \(m)" } else if let k = suite.first { t += p.trait == x.camp ? " L'adversaire répond \(san(k, q, x))." : " Tu peux répondre \(san(k, q, x))." }
        var d = "Mieux : \(san(b, p, x))."
        if let k = e.aVoir { if k.hasPrefix(san(b, p, x) + " ") { d = "Mieux : \(k)" } else { d += " \(k)" } }
        d += " Suite après \(s) : \(Notation.suite(v, depuis: p, style: x.style))."
        var actions: [ReponseConversation.Action] = e.theme.map { [.pratiquer(theme: $0)] } ?? []
        actions.append(.reviser(b))
        return .init(texte: t, detail: d, source: source(f), depart: p, variante: v, fleches: [c] + suite.prefix(1), actions: actions, suites: ["Que dois-je jouer ?"])
    }

    private static func mauvais(_ d: Demande, _ x: ContexteConversation, _ f: FaitsMoteur) -> ReponseConversation {
        guard let a = x.faute else {
            if let c = d.coup { return coup(c, x, f) }
            return .init(texte: "De quel coup parles-tu ? Écris-le, par exemple « Cf3 est-il mauvais ? », ou ouvre une faute dans le bilan d'une partie.", source: .limite, depart: x.position)
        }
        let l = Explicateur.repondre(a, niveau: x.niveau, erreurs: x.erreurs, style: x.style)
        guard let r = l.first(where: { $0.question == .pourquoi }) else { return limite(x) }
        let suite = l.filter { [.meilleur, .fonctionne, .reconnaitre].contains($0.question) }.map { "\($0.question == .meilleur ? "Meilleur coup : " : "")\($0.texte)" }
        var actions: [ReponseConversation.Action] = Explicateur.expliquer(a).theme.map { [.pratiquer(theme: $0)] } ?? []
        if let b = a.meilleure.first, a.position.estLegal(b) { actions.append(.reviser(b)) }
        let variante = [a.coup] + legale(a.refutation, depuis: a.position.apres(a.coup)).prefix(7)
        return .init(texte: r.texte, detail: suite.isEmpty ? nil : suite.joined(separator: " "), source: .bilan, depart: a.position, variante: variante, fleches: [a.coup], actions: actions, suites: ["Quels sont mes défauts ?"])
    }

    private static func prises(_ k: Case, _ p: Position) -> [Coup] {
        p.coupsLegaux().filter { $0.arrivee == k && p.pieceCapturee(par: $0) != nil && $0.promotion.map { $0 == .dame } != false }.sorted { Echanges.gain($0, dans: p) > Echanges.gain($1, dans: p) }
    }
    /// Pièce adverse dont parle la question.
    private static func cible(_ d: Demande, _ x: ContexteConversation) -> Case? {
        let p = x.position, l = p.pieces.filter { $0.1.couleur != x.camp && $0.1.type != .roi }
        if let c = d.coup, p.pieceCapturee(par: c) != nil { return c.arrivee }
        if let k = d.cases.last(where: { k in l.contains { $0.0 == k } }) { return k }
        guard let t = d.piece else { return nil }
        let m = l.filter { $0.1.type == t }
        // Plusieurs pièces possibles : celle que le joueur attaque, si elle est seule.
        return m.count == 1 ? m[0].0 : { a in a.count == 1 ? a[0].0 : nil }(m.filter { p.attaquants(de: $0.0, par: x.camp) != 0 })
    }
    private static func prendre(_ d: Demande, _ x: ContexteConversation, _ f: FaitsMoteur) -> ReponseConversation {
        let p = x.position
        guard let k = cible(d, x) else { return .init(texte: "Quelle pièce veux-tu prendre ? Indique sa case, par exemple « Pourquoi ne pas prendre en e5 ? ».", source: .limite, depart: p) }
        let nom = Phrase.piece(p, k)
        guard p.trait == x.camp else { return .init(texte: "Ce n'est pas à toi de jouer : \(nom) ne peut pas être \(p[k]!.type.estFeminin ? "prise" : "pris") maintenant.", source: .regles, depart: p, cases: [k]) }
        let l = prises(k, p)
        guard let c = l.first else {
            let attaquants = p.pieces.filter { $0.1.couleur == x.camp && p.attaquants(de: k, par: x.camp) & (1 << UInt64($0.0.rawValue)) != 0 }
            let t: String
            if attaquants.isEmpty { t = "Aucune de tes pièces n'attaque \(nom)." }
            else if p.echec { t = "Ton roi est en échec : tu dois d'abord y répondre, et prendre \(nom) n'y répond pas." }
            else if attaquants.allSatisfy({ $0.1.type == .roi }) { t = "Seul ton roi attaque \(nom), et la case est défendue : le roi ne peut pas s'y mettre en échec." }
            else { let a = attaquants.first { $0.1.type != .roi }!; t = "\(Phrase.majuscule(Phrase.piece(p, a.0))) est \(a.1.type.estFeminin ? "clouée" : "cloué") : bouger exposerait ton roi à un échec." }
            return .init(texte: t, source: .regles, depart: p, cases: [k] + attaquants.map(\.0), suites: ["Que dois-je jouer ?"])
        }
        var r = coup(c, x, f)
        let g = Echanges.gain(c, dans: p)
        if g < 0, !p.apres(c).estMat {
            r.texte = "Tu peux prendre \(nom), mais \(p[k]!.type.estFeminin ? "elle est défendue" : "il est défendu") et l'échange te coûte du matériel. " + r.texte
        } else if g >= 100, r.source != .limite, r.texte.contains("est une gaffe") || r.texte.contains("est une erreur") {
            r.texte = "La prise semble gratuite, mais elle cache un problème. " + r.texte
        }
        r.cases = [k]
        return r
    }

    private static func menace(_ x: ContexteConversation) -> ReponseConversation {
        let p = x.position
        if p.echec, p.trait == x.camp, let k = p.roi(x.camp) {
            let a = p.pieces.filter { $0.1.couleur != x.camp && p.attaquants(de: k, par: x.camp.adverse) & (1 << UInt64($0.0.rawValue)) != 0 }.map(\.0)
            return .init(texte: "Ton roi est en échec par \(Phrase.liste(a.map { Phrase.piece(p, $0) })). Compare les trois parades : fuir, bloquer ou prendre.", source: .regles, depart: p, cases: a, suites: ["Que dois-je jouer ?"])
        }
        guard let l = Menace.contre(x.camp, dans: p) else { return .init(texte: "Je ne peux pas chercher de menace dans cette position.", source: .limite, depart: p) }
        let serieuses = l.filter { $0.nature == .mat || DetecteurErreurs.gain($0) >= 100 }
        guard let m = serieuses.first else {
            return .init(texte: "Aucune menace immédiate : ni mat en un coup, ni pièce à prendre.", detail: "Je ne vérifie ici que les menaces directes. Pour les plans plus lointains, demande-moi le meilleur coup.", source: .regles, depart: p, suites: ["Que dois-je jouer ?", "Quel est mon meilleur plan ?"])
        }
        func minuscule(_ t: String) -> String { t.prefix(1).lowercased() + t.dropFirst() }
        return .init(texte: m.nature == .mat ? "Attention, \(minuscule(m.texte))" : "Attention : \(minuscule(m.texte))", detail: serieuses.count > 1 ? "Aussi : \(serieuses.dropFirst().map { minuscule($0.texte) }.joined(separator: " "))" : nil, source: .regles, depart: p, fleches: serieuses.map(\.coup), suites: ["Que dois-je jouer ?"])
    }

    private static func evaluation(_ x: ContexteConversation, _ f: FaitsMoteur) -> ReponseConversation {
        let p = x.position
        guard let l = f.lignes.first else { return sansMoteur(x) }
        let e = l.evaluation, c = (e.mat.map { $0 > 0 } ?? (e.probabiliteDeGain >= 0.5)) ? p.trait : p.trait.adverse, g = c == p.trait ? e : e.inverse
        let egal = force(g) == "sont à égalité", ecart = p.materiel(x.camp) - p.materiel(x.camp.adverse)
        var t = egal ? "La position est équilibrée." : "\(Phrase.majuscule(nomCamp(c))) \(force(g))."
        t += ecart == 0 ? " Le matériel est égal." : " Tu as l'équivalent \(abs(ecart) == 1 ? "d'un pion" : "de \(abs(ecart)) pions") de \(ecart > 0 ? "plus" : "moins")."
        return .init(texte: t, detail: "Évaluation, vue des Blancs : \(e.pourBlancs(trait: p.trait).texte).", source: source(f), depart: p, suites: ["Quel est mon meilleur plan ?"])
    }

    private static func roi(_ x: ContexteConversation, _ f: FaitsMoteur) -> ReponseConversation {
        let p = x.position, c = x.camp
        guard let k = p.roi(c) else { return limite(x) }
        if p.echec, p.trait == c { return menace(x) }
        if PhaseJeu.de(p) == .finale { return .init(texte: "En finale, le roi est une pièce d'attaque : rapproche-le du centre et des pions, en évitant les échecs.", source: .regles, depart: p, cases: [k], actions: [.finales], suites: ["Comment gagner cette finale ?"]) }
        let q = p.trait == c ? p : p.passer(), roque = q?.coupsLegaux().first { q!.estRoque($0) }
        if let r = roque, let q {
            var t = "Tu peux roquer : \(san(r, q, x)) met ton roi à l'abri et active ta tour."
            if p.trait == c, let l = f.lignes.first {
                if let m = f.lignes.first(where: { $0.coups.first == r }) { t += Classement.perte(avant: l.evaluation, apres: m.evaluation) < Classement.bon ? " Stockfish l'approuve." : " Mais Stockfish préfère d'abord \(san(l.coups[0], p, x))." }
                else { t += " Stockfish regarde d'abord \(san(l.coups[0], p, x)) : vérifie ce coup avant de roquer." }
            }
            return .init(texte: t, source: p.trait == c ? source(f) : .regles, depart: p, fleches: p.trait == c ? [r] : [], cases: [k])
        }
        let droits = c == .blanc ? !p.roques.isDisjoint(with: [.petitBlanc, .grandBlanc]) : !p.roques.isDisjoint(with: [.petitNoir, .grandNoir])
        let t = droits ? "Tu peux encore roquer plus tard : libère les cases entre ton roi et une tour, et évite de bouger ces deux pièces."
            : Detecteurs.roiExpose(c, dans: p) ? "Ton roi manque de pions devant lui. Garde des défenseurs près de lui, évite d'avancer d'autres pions et échange les pièces qui l'attaquent, surtout les dames."
            : "Ton roi a son abri de pions. Garde ces pions en place, sauf pour lui donner une case de fuite."
        return .init(texte: t, source: .regles, depart: p, cases: [k], suites: ["Quelle est la menace adverse ?"])
    }

    private static func plan(_ x: ContexteConversation, _ f: FaitsMoteur, finale: Bool) -> ReponseConversation {
        let p = x.position, c = x.camp, ph = PhaseJeu.de(p)
        guard let l = f.lignes.first else { return sansMoteur(x) }
        if finale, ph != .finale { return .init(texte: "Ce n'est pas encore une finale : il reste beaucoup de pièces.", source: .regles, depart: p, suites: ["Quel est mon meilleur plan ?"]) }
        let e = p.trait == c ? l.evaluation : l.evaluation.inverse, passes = Detecteurs.pionsPasses(c, dans: p), adverses = Detecteurs.pionsPasses(c.adverse, dans: p)
        if let m = e.mat, m != 0 {
            let v = Array(legale(l.coups, depuis: p).prefix(12))
            return .init(texte: m > 0 ? "Le plan est simple : tu peux forcer le mat en \(Phrase.coups(m))." : "L'adversaire peut forcer le mat en \(Phrase.coups(-m)) : joue les coups qui le retardent le plus, il peut encore se tromper.",
                         detail: "Suite prévue : \(Notation.suite(v, depuis: p, style: x.style)).", source: source(f), depart: p, variante: v, fleches: Array(v.prefix(1)), suites: ["Que dois-je jouer ?"])
        }
        var t: [String] = []
        if finale, e.probabiliteDeGain < 0.6 { t.append(e.probabiliteDeGain < 0.4 ? "Cette finale est difficile : cherche d'abord la nulle." : "Cette finale est proche de l'égalité : rien ne garantit le gain.") }
        switch ph {
        case .ouverture:
            let n = DetecteurErreurs.nonDeveloppees(c, p)
            if n > 0 { t.append("Termine ton développement : \(n == 1 ? "une pièce légère attend" : "\(n) pièces légères attendent") encore.") }
            t.append("Garde une présence au centre et mets ton roi à l'abri.")
        case .milieu, .finale:
            if !passes.isEmpty { t.append("Avance ton pion passé en \(passes[0].nom) avec le soutien de tes pièces.") }
            if !adverses.isEmpty { t.append("Bloque le pion passé adverse en \(adverses[0].nom).") }
            let g = p.materiel(c) - p.materiel(c.adverse)
            if g >= 2 { t.append("Tu as plus de matériel : échange les pièces, garde des pions.") } else if g <= -2 { t.append("Tu as moins de matériel : garde les pièces et cherche des complications.") }
            if ph == .finale { t.append("Active ton roi.") }
            if t.isEmpty { t.append("Pas de cible évidente : améliore ta pièce la moins active.") }
        }
        let v = Array(legale(l.coups, depuis: p).prefix(10)), s = p.trait == c ? Explicateur.plan(v, depuis: p, style: x.style) : []
        return .init(texte: t.prefix(x.niveau == .debutant ? 2 : 4).joined(separator: " "), detail: s.isEmpty ? "Suite prévue par Stockfish : \(Notation.suite(v, depuis: p, style: x.style))." : "Stockfish commence par \(san(v[0], p, x)), puis \(Phrase.liste(s)).",
                     source: source(f), depart: p, variante: v, fleches: Array(v.prefix(1)), actions: ph == .finale ? [.finales] : [], suites: ["Que dois-je jouer ?"])
    }

    // MARK: Joueur

    private static func defauts(_ x: ContexteConversation) -> ReponseConversation {
        let l = x.profil.habitudes.filter(\.estRecurrente).prefix(3)
        guard let h = l.first else {
            let c = x.profil.competences.filter { $0.score != nil && $0.confiance >= 0.4 }.min { $0.score! < $1.score! }
            return .init(texte: c.map { "Aucune erreur ne revient assez pour parler d'habitude. Ta compétence la plus basse : \($0.competence.nom.lowercased()), \(Int($0.score!.rounded())) sur 100." } ?? "Je n'ai pas encore assez de données. Analyse au moins trois parties, et je te dirai ce qui revient.",
                         source: c == nil ? .limite : .progression, depart: x.position, actions: c == nil ? [] : [.profil])
        }
        return .init(texte: "Ce qui te coûte le plus : \(h.faiblesse.nom.lowercased()), dans \(h.parties) parties sur \(h.surParties). \(h.faiblesse.repere)",
                     detail: l.count > 1 ? "Ensuite : \(Phrase.liste(l.dropFirst().map { "\($0.faiblesse.nom.lowercased()) (\($0.parties) sur \($0.surParties))" }))." : nil, source: .progression, depart: x.position, actions: [.profil], suites: ["Que dois-je travailler aujourd'hui ?"])
    }
    private static func ouverture(_ x: ContexteConversation) -> ReponseConversation {
        let l = x.profil.ouvertures.filter { $0.parties >= 3 }.sorted { ($0.taux, $0.parties) > ($1.taux, $1.parties) }
        let conseil = x.profil.conseillees.isEmpty ? nil : "À ton niveau, tu peux essayer : \(Phrase.liste(x.profil.conseillees))."
        guard let o = l.first else { return .init(texte: "Je n'ai pas assez de parties pour connaître ton style : il en faut au moins trois avec la même ouverture. \(conseil ?? "")".trimmingCharacters(in: .whitespaces), source: .limite, depart: x.position, actions: [.ouvertures]) }
        return .init(texte: "Celle qui te réussit le mieux : \(o.nom), avec \(Int((o.taux * 100).rounded())) % des points en \(o.parties) parties.", detail: [l.count > 1 ? "La moins réussie : \(l.last!.nom), \(Int((l.last!.taux * 100).rounded())) %." : nil, o.parties < 10 ? "Peu de parties : ce résultat peut changer vite." : nil, conseil].compactMap { $0 }.joined(separator: " "),
                     source: .progression, depart: x.position, actions: [.ouvertures])
    }
    private static func travailler(_ x: ContexteConversation) -> ReponseConversation {
        guard !x.profil.seance.isEmpty else { return .init(texte: "Commence par la leçon suivante de ton parcours, puis joue une partie longue et lis son bilan.", source: .progression, depart: x.position, actions: [.seance]) }
        let h = x.profil.habitudes.first(where: \.estRecurrente)
        return .init(texte: "Ta séance du jour : \(Phrase.liste(x.profil.seance.map { $0.prefix(1).lowercased() + $0.dropFirst() })).\(h.map { " Priorité : \($0.faiblesse.nom.lowercased())." } ?? "")", source: .progression, depart: x.position, actions: [.seance], suites: ["Quels sont mes défauts ?"])
    }
}

/// Contrôle d'un texte reformulé : il ne doit rien ajouter aux faits.
public enum Fidelite {
    /// Nombres, cases et coups cités.
    static func faits(_ t: String) -> Set<String> {
        Set(t.split(whereSeparator: { " ,;:?!()«»\"\n\u{00A0}\u{202F}'’–—".contains($0) }).compactMap { m in
            let s = m.trimmingCharacters(in: CharacterSet(charactersIn: ".…"))
            return s.contains(where: \.isNumber) || s.contains("O\u{2011}O") || s.contains("O-O") ? s.replacingOccurrences(of: "\u{2011}", with: "-") : nil
        })
    }
    public static func respecte(_ reformule: String, original: String) -> Bool {
        let r = reformule.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !r.isEmpty, r.count <= max(120, original.count * 2) else { return false }
        return faits(r).isSubset(of: faits(original))
    }
}
