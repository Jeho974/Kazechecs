import Foundation
import Moteurs
import ReglesEchecs

/// Explication d'une faute, composée uniquement de faits vérifiés.
public struct Explication: Sendable, Hashable {
    /// Ce que le coup joué permet à l'adversaire.
    public var permet: String?
    /// Ce qu'il fallait voir.
    public var aVoir: String?
    public var motifs: [Motif]
    /// Thème principal, pour les statistiques et la révision.
    public var theme: String? { motifs.first?.theme }
    /// Faux si aucun motif n'a été reconnu : on n'affiche alors que la variante et l'évaluation.
    public var estCertaine: Bool { permet != nil || aVoir != nil }
}

/// Formules françaises accordées.
enum Phrase {
    static func liste(_ l: [String]) -> String {
        guard let d = l.last else { return "" }
        return l.count == 1 ? d : l.dropLast().joined(separator: ", ") + " et " + d
    }
    /// « le cavalier en f3 »
    static func piece(_ p: Position, _ c: Case) -> String {
        guard let q = p[c] else { return "la case \(c.nom)" }
        return "\(q.type.nomAvecArticle) en \(c.nom)"
    }
    static func indefini(_ t: TypePiece) -> String { (t.estFeminin ? "une " : "un ") + t.nom }
    static func du(_ t: TypePiece) -> String { (t.estFeminin ? "de la " : "du ") + t.nom }
    static func majuscule(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func coups(_ n: Int) -> String { n == 1 ? "un coup" : "\(n) coups" }
}

public enum Explicateur {
    /// Gain matériel (en points) obtenu par le camp au trait en suivant la variante jusqu'à une position calme.
    static func gainMateriel(_ ligne: [Coup], depuis p: Position, maximum: Int = 7) -> (points: Int, demiCoups: Int) {
        let camp = p.trait
        func bilan(_ q: Position) -> Int { q.materiel(camp) - q.materiel(camp.adverse) }
        let depart = bilan(p)
        var q = p, resultat = (0, 0)
        for (i, c) in ligne.prefix(maximum).enumerated() {
            guard q.estLegal(c) else { break }
            q = q.apres(c)
            // On ne compte qu'après la réponse adverse, quand plus aucune prise rentable n'est en suspens.
            let calme = q.trait == camp || Echanges.enPrise(camp, dans: q).isEmpty
            if calme, !q.echec { resultat = (bilan(q) - depart, i + 1) }
        }
        return resultat
    }

    /// Décrit le motif principal d'un coup fort, si son effet est confirmé par la variante du moteur.
    static func decrire(_ c: Coup, suite: [Coup], dans p: Position, evaluation: Evaluation) -> (texte: String, motif: Motif)? {
        let san = Notation.san(c, dans: p), q = p.apres(c)
        if let m = evaluation.mat, m > 0 {
            if m == 1 || q.estMat {
                let couloir = Detecteurs.estCouloir(q)
                return ("\(san) donne mat\(couloir ? " sur la dernière rangée : le roi est enfermé derrière ses pions" : "")", couloir ? .matDuCouloir : .mat(en: 1))
            }
            return ("\(san) force le mat en \(Phrase.coups(m))", .mat(en: m))
        }
        let gain = gainMateriel(suite, depuis: p).points
        let motifs = Detecteurs.apres(c, dans: p)
        // Prise directe d'une pièce mal défendue.
        if let prise = p.pieceCapturee(par: c), prise.type != .pion, Echanges.gain(c, dans: p) >= 150, gain >= 2 {
            let defendue = p.attaquants(de: c.arrivee, par: p.trait.adverse) != 0
            return ("\(san) gagne \(Phrase.piece(p, c.arrivee)), \(defendue ? "insuffisamment défendu" : "non défendu")\(prise.type.estFeminin ? "e" : "")",
                    .pieceEnPrise(c.arrivee, prise))
        }
        guard gain >= 1 || motifs.contains(where: { if case .promotion = $0 { true } else { false } }) else { return nil }
        for m in motifs {
            switch m {
            case .echecDouble where gain >= 2:
                return ("\(san) donne un échec double : seul le roi peut répondre", m)
            case .fourchette(let a, let cibles) where gain >= 2:
                let noms = Phrase.liste(cibles.prefix(3).map { Phrase.piece(q, $0) })
                return ("\(san) crée une fourchette : \(Phrase.piece(q, a)) attaque \(noms)", m)
            case .decouverte(let par, let cible) where gain >= 2:
                return ("\(san) ouvre une attaque à la découverte : \(Phrase.piece(q, par)) vise \(Phrase.piece(q, cible))", m)
            case .enfilade(let devant, let derriere, let par) where gain >= 2:
                return ("\(san) crée une enfilade : \(Phrase.piece(q, par)) vise \(Phrase.piece(q, devant)) et, derrière, \(Phrase.piece(q, derriere))", m)
            case .clouage(let k, let par, let derriere, let absolu) where gain >= 2:
                let fin = absolu ? "ne peut plus bouger sans exposer le roi" : "ne peut plus bouger sans livrer \(Phrase.piece(q, derriere))"
                return ("\(san) cloue une pièce : \(Phrase.piece(q, k)), visé\(q[k]!.type.estFeminin ? "e" : "") par \(Phrase.piece(q, par)), \(fin)", m)
            case .promotion(let k):
                return ("\(san) transforme le pion en \(q[k]!.type.nom)", m)
            default: continue
            }
        }
        // Pièce enfermée : l'adversaire n'a aucune façon de sauver la pièce attaquée.
        if gain >= 2, let m = Detecteurs.piegees(q.trait, dans: q).first, case .piecePiegee(let k, let x) = m {
            return ("\(san) enferme \(Phrase.piece(q, k)) : \(x.type.estFeminin ? "elle" : "il") n'a plus de case sûre", m)
        }
        return nil
    }

    public static func expliquer(_ a: CoupAnalyse) -> Explication {
        var e = Explication(permet: nil, aVoir: nil, motifs: [])
        let q = a.position.apres(a.coup)
        // 1. Ce que le coup permet : premier coup de la réfutation du moteur.
        if let r = a.refutation.first, q.estLegal(r) {
            if let d = decrire(r, suite: a.refutation, dans: q, evaluation: a.apres.inverse) {
                // Un gain déjà possible avant le coup n'est pas la conséquence de ce coup, sauf s'il fallait y parer.
                e.permet = d.texte + "."
                e.motifs.append(d.motif)
            }
        }
        // 2. Ce qu'il fallait voir : premier coup de la meilleure variante.
        if let b = a.meilleure.first, b != a.coup, a.position.estLegal(b) {
            if let d = decrire(b, suite: a.meilleure, dans: a.position, evaluation: a.avant) {
                e.aVoir = d.texte + "."
                if !e.motifs.contains(d.motif) { e.motifs.append(d.motif) }
            } else if case .pieceEnPrise(let k, _)? = e.motifs.first {
                // Le meilleur coup sauve-t-il la pièce qui était visée ?
                let origine = a.coup.arrivee == k ? a.coup.depart : k
                let s = Notation.san(b, dans: a.position), n = a.position.apres(b)
                if b.depart == origine, Echanges.meilleurePrise(de: b.arrivee, dans: n) == nil {
                    e.aVoir = "\(s) mettait \(Phrase.piece(a.position, origine)) à l'abri."
                } else if a.position[k] != nil, a.coup.arrivee != k, n[k] != nil, Echanges.meilleurePrise(de: k, dans: n) == nil {
                    e.aVoir = "\(s) protégeait \(Phrase.piece(a.position, k))."
                }
            }
        }
        return e
    }

    // MARK: Indices

    public enum Palier: Int, Sendable, CaseIterable { case idee = 1, piece, coup }

    /// Indice progressif : l'idée, puis la pièce, puis le coup.
    public static func indice(_ palier: Palier, position p: Position, ligne: [Coup], evaluation: Evaluation) -> String? {
        guard let c = ligne.first, let t = p.type(sur: c.depart) else { return nil }
        switch palier {
        case .idee:
            if let m = evaluation.mat, m > 0 { return m == 1 ? "Il y a un mat en un coup." : "Le roi adverse est en danger : cherche une suite forcée." }
            if p.echec { return "Ton roi est en échec : fuir, bloquer ou prendre ? Compare les trois." }
            if let d = decrire(c, suite: ligne, dans: p, evaluation: evaluation) {
                switch d.motif {
                case .pieceEnPrise: return "Une pièce adverse est mal défendue."
                case .fourchette: return "Une pièce peut attaquer deux cibles à la fois."
                case .clouage: return "Regarde les pièces adverses alignées : l'une peut être clouée."
                case .enfilade: return "Deux pièces adverses sont alignées, la plus précieuse devant."
                case .decouverte: return "En bougeant une pièce, tu peux en libérer une autre."
                case .echecDouble: return "Cherche un échec donné par deux pièces à la fois."
                case .promotion: return "Un pion est proche de son but."
                case .piecePiegee: return "Une pièce adverse manque de cases."
                default: break
                }
            }
            if let menace = Echanges.enPrise(p.trait, dans: p).first(where: { $0.gain >= 150 }) {
                return "Attention, une de tes pièces est menacée : \(Phrase.piece(p, menace.case))."
            }
            if p.estRoque(c) { return "Pense à la sécurité de ton roi." }
            return "Rien de forcé ici : compare les échecs, les prises et les menaces, puis améliore une pièce."
        case .piece:
            return "Regarde \(Phrase.piece(p, c.depart))."
        case .coup:
            return p.estRoque(c) ? "Joue le \(c.arrivee.colonne == 6 ? "petit" : "grand") roque." : "Joue \(Notation.san(c, dans: p)) : \(t.nom) de \(c.depart.nom) à \(c.arrivee.nom)."
        }
    }
}
