import Foundation
import ReglesEchecs

/// Ce que le joueur demande au coach.
public enum Intention: String, Sendable, Hashable, CaseIterable {
    case mauvais, prendre, menace, recommande, jouer, coup, evaluation, roi, finale, plan, defauts, ouverture, travailler, definition, inconnue
}

public struct Demande: Sendable, Hashable {
    public var intention: Intention
    /// Coup légal nommé dans la question.
    public var coup: Coup?
    public var cases: [Case] = []
    public var piece: TypePiece?
    /// Terme du glossaire demandé.
    public var terme: String?
    public init(_ i: Intention, coup: Coup? = nil, cases: [Case] = [], piece: TypePiece? = nil, terme: String? = nil) { intention = i; self.coup = coup; self.cases = cases; self.piece = piece; self.terme = terme }
}

/// Lecture d'une question en français, sans réseau ni modèle : des mots clés, des cases et des coups légaux.
public enum Comprehension {
    static func simplifier(_ t: String) -> String {
        " " + t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr")).lowercased()
            .map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined().split(separator: " ").joined(separator: " ") + " "
    }
    private static let pieces: [(String, TypePiece)] = [("pion", .pion), ("cavalier", .cavalier), ("fou", .fou), ("tour", .tour), ("dame", .dame), ("reine", .dame), ("roi", .roi)]

    public static func lire(_ question: String, dans p: Position, termes: [String] = []) -> Demande {
        let t = simplifier(question), mots = t.split(separator: " ").map(String.init)
        func un(_ l: String...) -> Bool { l.contains { t.contains($0) } }
        var d = Demande(.inconnue)
        d.cases = mots.compactMap { $0.count == 2 ? Case($0) : nil }
        d.piece = pieces.first { p in mots.contains { $0 == p.0 || $0 == p.0 + "s" } }?.1
        // Les coups gardent leurs majuscules : « Fc4 » n'est pas « fc4 ».
        for m in question.split(whereSeparator: { " ,;?!()«»\"\u{00A0}".contains($0) }) where m.count >= 2 {
            let s = String(m).trimmingCharacters(in: CharacterSet(charactersIn: ".:'’"))
            if let c = Notation.lire(s, dans: p) ?? Notation.lire(s, dans: p, style: .internationale) { d.coup = c; break }
        }
        let chercheTerme = un("c est quoi", "qu est ce", "definition", "definir", "veut dire", "signifie", "que signifie", "explique moi le mot")
        if chercheTerme {
            // Le terme le plus long l'emporte : « pion passé protégé » avant « pion passé ».
            d.terme = termes.filter { let s = simplifier($0).trimmingCharacters(in: .whitespaces); return t.contains(" \(s) ") || t.contains(" \(s)s ") }.max { $0.count < $1.count }
        }
        d.intention = if d.terme != nil { .definition }
            else if un("mes defauts", "mes faiblesses", "points faibles", "point faible", "mes erreurs", "je me trompe", "mes habitudes") { .defauts }
            else if un("travailler", "entrainer", "entraine", "progresser", "seance", "aujourd hui") { .travailler }
            else if un("ouverture", "repertoire") { .ouverture }
            else if un("prendre", "capturer", "manger", " prends ", " prenne ") { .prendre }
            else if un("menac", "danger", " veut faire", "veut l adversaire", "prepare l adversaire") { .menace }
            else if un("stockfish", "recommand", "conseille ce", "propose ce", "pourquoi ce coup est il bon", "pourquoi est ce le meilleur") { .recommande }
            else if un("mauvais", "gaffe", "faute", "pas bon", "une erreur", "imprecision", "etait faux") { .mauvais }
            else if un("mon roi", "roquer", "le roque", "securite") { .roi }
            else if un("finale") { .finale }
            else if un(" plan ", "strategie", "que faire ensuite", "quoi faire", "idee", "comment gagner", "comment continuer") { .plan }
            else if un("qui est mieux", "qui gagne", "evaluation", "avantage", "suis je mieux", "suis je perdu", "position est elle", "qui a le dessus") { .evaluation }
            else if un("que jouer", "quoi jouer", "dois je jouer", "meilleur coup", "quel coup", "que joue", "bon coup", "aide moi", "un indice") && d.coup == nil { .jouer }
            else if d.coup != nil { .coup }
            else { .inconnue }
        return d
    }
}
