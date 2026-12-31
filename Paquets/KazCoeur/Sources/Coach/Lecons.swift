import Foundation
import Moteurs
import ReglesEchecs

/// Profondeur des explications du coach.
public enum NiveauExplication: String, Sendable, Codable, CaseIterable, Identifiable {
    case debutant, intermediaire, avance
    public var id: String { rawValue }
    public var nom: String { switch self { case .debutant: "Simple"; case .intermediaire: "Détaillé"; case .avance: "Complet" } }
}

/// Une question que le joueur peut se poser sur une faute, sa réponse et ce qu'il faut regarder sur l'échiquier.
public struct ReponseCoach: Sendable, Hashable, Identifiable {
    public enum Question: String, Sendable, Hashable, CaseIterable {
        case pourquoi, menace, vulnerable, meilleur, fonctionne, reponse, plan, reconnaitre
        public var texte: String {
            switch self {
            case .pourquoi: "Pourquoi ce coup est-il mauvais ?"
            case .menace: "Quelle était la menace ?"
            case .vulnerable: "Quelle pièce est vulnérable ?"
            case .meilleur: "Quel était le meilleur coup ?"
            case .fonctionne: "Pourquoi fonctionne-t-il ?"
            case .reponse: "Que pouvait répondre l'adversaire ?"
            case .plan: "Quel plan suivre ensuite ?"
            case .reconnaitre: "Comment le reconnaître la prochaine fois ?"
            }
        }
    }
    /// Position sur laquelle se lisent les flèches et les cases.
    public enum Vue: Sendable, Hashable { case avant, apres, apresMeilleur }
    public var question: Question
    public var texte: String
    public var vue: Vue
    public var fleches: [Coup]
    public var cases: [Case]
    public var id: Question { question }
}

extension Explicateur {
    /// Réponses vérifiées aux questions du joueur. Une question sans réponse sûre est absente.
    public static func repondre(_ a: CoupAnalyse, niveau n: NiveauExplication, erreurs: [ErreurReconnue], style: StyleNotation = .francaise) -> [ReponseCoach] {
        let p = a.position, moi = p.trait, q = p.apres(a.coup), e = expliquer(a)
        var l: [ReponseCoach] = []
        func dire(_ x: ReponseCoach.Question, _ t: String, _ v: ReponseCoach.Vue, _ f: [Coup] = [], _ c: [Case] = []) { l.append(.init(question: x, texte: t, vue: v, fleches: f, cases: c)) }
        let perdu = Int(a.perte.rounded()), longueur = n == .avance ? 10 : 4
        let refutation = a.refutation.first.flatMap { q.estLegal($0) ? $0 : nil }
        let meilleur = a.meilleure.first.flatMap { p.estLegal($0) && $0 != a.coup ? $0 : nil }

        // Pourquoi
        var raison = e.permet ?? erreurs.first { $0.role == .commise }.map { cause($0.faiblesse, a) }
            ?? (refutation == nil ? "" : "Aucun motif simple ne l'explique : la position devient seulement moins bonne.")
        if n != .debutant, let r = refutation, a.refutation.count > 1 || e.permet == nil { raison += " Suite prévue : \(Notation.suite(a.refutation, depuis: q, style: style, max: longueur))." ; _ = r }
        if n == .avance { raison += " Vue des Blancs, l'évaluation passe de \(a.avant.pourBlancs(trait: moi).texte) à \(a.apres.pourBlancs(trait: moi).texte), soit \(perdu) % de chances en moins." }
        else if e.permet == nil, perdu > 0 { raison += " Tu perds environ \(perdu) % de chances de gagner." }
        if !raison.isEmpty { dire(.pourquoi, raison.trimmingPrefix(while: { $0 == " " }).description, .apres, refutation.map { [$0] } ?? []) }

        // Menace présente avant le coup
        if n != .debutant || erreurs.contains(where: { $0.faiblesse == .menaceIgnoree }) {
            if let m = Menace.contre(moi, dans: p)?.first(where: { $0.nature == .mat || DetecteurErreurs.gain($0) >= DetecteurErreurs.serieux }) {
                dire(.menace, "L'adversaire menaçait déjà \(Notation.san(m.coup, dans: p.trait == moi ? p.passer() ?? p : p, style: style)). \(m.texte)", .avant, [m.coup])
            } else if n == .avance, !p.echec { dire(.menace, "Avant ton coup, aucune menace immédiate : ni mat en un coup, ni pièce à prendre.", .avant) }
        }
        // Pièce vulnérable après le coup
        if !q.estMat, let v = Echanges.enPrise(moi, dans: q).first, v.gain >= 100 {
            dire(.vulnerable, "\(Phrase.majuscule(Phrase.piece(q, v.case))) peut être \(v.piece.type.estFeminin ? "prise" : "pris").", .apres, [], [v.case])
        }
        // Meilleur coup
        if let b = meilleur {
            let san = Notation.san(b, dans: p, style: style), r = p.apres(b)
            dire(.meilleur, n == .debutant ? "\(san)." : "\(san) (\(a.avant.pourBlancs(trait: moi).texte)). Suite : \(Notation.suite(a.meilleure, depuis: p, style: style, max: longueur)).", .avant, [b])
            let raisons = atouts(b, a, e)
            if !raisons.isEmpty { dire(.fonctionne, raisons.prefix(n == .debutant ? 1 : 3).joined(separator: " "), .apresMeilleur, [], [b.arrivee]) }
            if n == .avance {
                if a.meilleure.count > 1, r.estLegal(a.meilleure[1]) {
                    let d = a.meilleure[1], choix = r.coupsLegaux().count
                    dire(.reponse, "\(choix == 1 ? "Un seul coup légal" : "La meilleure défense") : \(Notation.san(d, dans: r, style: style)).", .apresMeilleur, [d])
                }
                let suite = plan(a.meilleure, depuis: p, style: style)
                if !suite.isEmpty { dire(.plan, "Dans la variante de Stockfish, tu continues avec \(Phrase.liste(suite)).", .apresMeilleur) }
            }
        }
        if let f = erreurs.first?.faiblesse { dire(.reconnaitre, f.repere, .avant) }
        return l
    }

    /// Cause positionnelle, énoncée à partir de ce que le détecteur a vérifié.
    private static func cause(_ f: Faiblesse, _ a: CoupAnalyse) -> String {
        let moi = a.position.trait, q = a.position.apres(a.coup)
        switch f {
        case .echangeDefavorable: return "L'échange te coûte du matériel : l'adversaire reprend avec profit."
        case .developpement: return "Ce coup ne sort aucune pièce, alors que \(DetecteurErreurs.nonDeveloppees(moi, q)) de tes cavaliers et fous attendent encore."
        case .dameSortie: return "La dame sort alors que \(DetecteurErreurs.nonDeveloppees(moi, q)) de tes cavaliers et fous n'ont pas bougé."
        case .roiExpose: return "Ton roi perd son abri de pions."
        case .structure: return "Tes pions sont affaiblis : tu as un pion isolé ou doublé de plus."
        case .finale: return "En finale, chaque coup compte, et celui-ci ralentit ton plan."
        case .avantagePerdu: return "Tu étais nettement mieux, et ce coup laisse l'adversaire revenir."
        case .tempsPresse: return "Il te restait très peu de temps."
        default: return ""
        }
    }
    /// Qualités vérifiables du meilleur coup.
    static func atouts(_ b: Coup, _ a: CoupAnalyse, _ e: Explication) -> [String] {
        let p = a.position, moi = p.trait, r = p.apres(b)
        var l: [String] = []
        if let t = e.aVoir { l.append(t) }
        if p.echec { l.append("Il répond à l'échec.") }
        else {
            let avant = Echanges.enPrise(moi, dans: p).filter { $0.gain >= DetecteurErreurs.serieux }, apres = Echanges.enPrise(moi, dans: r).filter { $0.gain >= DetecteurErreurs.serieux }
            if e.aVoir == nil, !avant.isEmpty, apres.isEmpty { l.append("Il met fin à la menace sur \(Phrase.piece(p, avant[0].case)).") }
        }
        if p.estRoque(b) { l.append("Il met ton roi à l'abri et active ta tour.") }
        else if a.phase == .ouverture, DetecteurErreurs.developpe(b, p) { l.append("Il développe \(Phrase.piece(p, b.depart)).") }
        if e.aVoir == nil, r.echec, !r.estMat { l.append("Il donne échec, ce qui limite les réponses.") }
        if Detecteurs.pionsPasses(moi, dans: r).count > Detecteurs.pionsPasses(moi, dans: p).count { l.append("Il crée un pion passé.") }
        return l
    }
    /// Prochains coups du joueur dans la variante, hors reprises immédiates.
    private static func plan(_ ligne: [Coup], depuis p: Position, style: StyleNotation) -> [String] {
        var q = p, l: [String] = []
        for (i, c) in ligne.prefix(7).enumerated() {
            guard q.estLegal(c) else { break }
            if i >= 2, i % 2 == 0 { l.append(Notation.san(c, dans: q, style: style)) }
            q = q.apres(c)
        }
        return l
    }
}

// MARK: Mes erreurs

/// Façon de travailler une position tirée d'une partie.
public enum ExerciceErreur: String, Sendable, Codable, CaseIterable, Identifiable {
    case meilleurCoup, menace, sauver, convertir, mat, defendre
    public var id: String { rawValue }
    public var nom: String {
        switch self {
        case .meilleurCoup: "Trouver le meilleur coup"
        case .menace: "Identifier la menace"
        case .sauver: "Sauver une position"
        case .convertir: "Convertir un avantage"
        case .mat: "Trouver le mat"
        case .defendre: "Défendre une position"
        }
    }
    public var consigne: String {
        switch self {
        case .meilleurCoup: "Trouve un meilleur coup que dans ta partie."
        case .menace: "Joue le coup que l'adversaire menaçait."
        case .sauver: "Tu es moins bien : trouve le coup qui tient."
        case .convertir: "Tu es nettement mieux : garde l'avantage."
        case .mat: "Trouve le mat."
        case .defendre: "L'adversaire menace : trouve la parade."
        }
    }

    /// Exercices que cette faute permet vraiment de poser.
    public static func possibles(_ a: CoupAnalyse) -> [ExerciceErreur] {
        guard let b = a.meilleure.first, a.position.estLegal(b) else { return [] }
        var l: [ExerciceErreur] = [.meilleurCoup]
        let g = a.avant.probabiliteDeGain
        if menace(a) != nil { l += [.menace, .defendre] }
        if let m = a.avant.mat, m > 0, m <= 5 { l.append(.mat) } else if g >= 0.75 { l.append(.convertir) }
        // Il doit rester quelque chose à sauver.
        if (0.12..<0.4).contains(g) { l.append(.sauver) }
        return l
    }
    /// Menace sérieuse présente avant le coup, vérifiée par les échanges ou par un mat.
    public static func menace(_ a: CoupAnalyse) -> Menace? {
        Menace.contre(a.position.trait, dans: a.position)?.first { $0.nature == .mat || DetecteurErreurs.gain($0) >= DetecteurErreurs.serieux }
    }
    /// Vrai si ce coup adverse est une menace réelle : un mat, ou un gain de matériel confirmé par les échanges.
    public static func estMenace(_ c: Coup, _ a: CoupAnalyse) -> Bool {
        guard let q = a.position.passer(), q.estLegal(c) else { return false }
        return q.apres(c).estMat || (q.pieceCapturee(par: c) != nil && Echanges.gain(c, dans: q) >= DetecteurErreurs.serieux)
    }
    /// Un autre coup est accepté s'il atteint le même but : `avant` et `apres` sont vus par le joueur.
    public func accepte(avant: Evaluation, apres: Evaluation) -> Bool {
        if self == .mat || (avant.mat ?? 0) > 0 { return (apres.mat ?? -1) >= 0 && apres.probabiliteDeGain == 1 }
        let perte = Classement.perte(avant: avant, apres: apres)
        if self == .convertir { return perte < Classement.bon && apres.probabiliteDeGain >= 0.72 }
        return perte < Classement.bon
    }
    /// Difficulté estimée : niveau auquel la moitié des joueurs trouveraient le coup, d'après Maia ; à défaut, selon la nature de la faute.
    public static func difficulte(_ a: CoupAnalyse, elo: Double) -> Int {
        if let h = a.humainMeilleur { let p = min(0.97, max(0.03, h)); return Int(min(2800, max(400, elo + 400 * log10((1 - p) / p)))) }
        let calme = a.meilleure.first.map { a.position.pieceCapturee(par: $0) == nil && !a.position.apres($0).echec } ?? true
        return Int(min(2800, max(400, elo + (calme ? 150 : -50))))
    }
}
