import Foundation

/// Résultats cumulés sur un thème.
public struct BilanTheme: Sendable, Hashable, Codable {
    public var theme: String
    public var reussis: Int
    public var rates: Int
    public init(theme: String, reussis: Int, rates: Int) { self.theme = theme; self.reussis = reussis; self.rates = rates }
    public var total: Int { reussis + rates }
    /// Taux de réussite lissé : deux essais fictifs à 50 % évitent de conclure trop vite.
    public var taux: Double { (Double(reussis) + 1) / (Double(total) + 2) }
}

public enum EtapeSeance: Sendable, Hashable, Codable, Identifiable {
    case revision(nombre: Int)
    case lecon(id: String)
    /// Trois questions sur une leçon déjà validée.
    case revoirLecon(id: String)
    case puzzles(nombre: Int, theme: String?)
    case erreurs(nombre: Int)
    case ouvertures(nombre: Int)
    case finale(id: String)
    case partie(minutes: Int)
    public var id: String { "\(self)" }
    /// Durée estimée, en minutes.
    public var minutes: Int {
        switch self {
        case .revision(let n), .erreurs(let n): max(2, n / 2 + 1)
        case .lecon: 7
        case .revoirLecon: 2
        case .puzzles(let n, _): max(2, n)
        case .ouvertures(let n): max(2, n / 3 + 1)
        case .finale: 5
        case .partie(let m): m
        }
    }
}

/// Ce que le joueur cherche avant tout.
public enum ObjectifJoueur: String, Sendable, Codable, CaseIterable, Identifiable {
    case apprendre, tactique, parties, tournois
    public var id: String { rawValue }
    public var nom: String {
        switch self {
        case .apprendre: "Apprendre à mon rythme"
        case .tactique: "Voir les combinaisons"
        case .parties: "Mieux jouer mes parties"
        case .tournois: "Préparer des tournois"
        }
    }
}

/// Point à travailler, tiré des parties ou des puzzles.
public struct CibleTravail: Sendable, Hashable {
    public var theme: String?
    public var lecon: String?
    public init(theme: String?, lecon: String?) { self.theme = theme; self.lecon = lecon }
}

/// Ce que l'app sait du joueur au moment de composer sa séance.
public struct EtatJoueur: Sendable {
    public var themes: [BilanTheme] = []
    public var erreursDues = 0
    public var puzzlesDus = 0
    public var ouverturesDues = 0
    /// Leçons validées à revoir, la plus en retard d'abord.
    public var leconsDues: [String] = []
    public var prochaineLecon: String?
    /// Leçon liée à chaque thème, si elle n'est pas encore terminée.
    public var leconsDesThemes: [String: String] = [:]
    /// Finale la moins maîtrisée.
    public var finale: String?
    /// Perte moyenne en finale nettement supérieure aux autres phases.
    public var finaleFaible = false
    /// Habitudes et compétences à travailler, la plus importante d'abord.
    public var cibles: [CibleTravail] = []
    public var objectif: ObjectifJoueur?
    /// Numéro du jour : les points faibles se relaient d'un jour à l'autre.
    public var jour = 0
    public init() {}
}

public enum Planificateur {
    public static let durees = [5, 10, 15, 20, 30, 45, 60]

    /// Point faible : le thème au taux le plus bas, avec au moins quatre essais et moins de 65 % de réussite.
    public static func pointFaible(_ t: [BilanTheme]) -> BilanTheme? { pointsFaibles(t).first }
    static func pointsFaibles(_ t: [BilanTheme]) -> [BilanTheme] {
        t.filter { $0.total >= 4 && $0.taux < 0.65 }.sorted { ($0.taux, -$0.total, $0.theme) < ($1.taux, -$1.total, $1.theme) }
    }
    /// Points à travailler, sans doublon : ce que montrent les parties, puis ce que montrent les puzzles.
    static func cibles(_ e: EtatJoueur) -> [CibleTravail] {
        var l: [CibleTravail] = []
        for c in e.cibles + pointsFaibles(e.themes).map({ CibleTravail(theme: $0.theme, lecon: e.leconsDesThemes[$0.theme]) }) where !l.contains(where: { $0.theme == c.theme }) { l.append(c) }
        return l
    }

    /// Compose une séance : les révisions dues d'abord, ensuite un point faible, enfin du neuf.
    public static func composer(minutes: Int, etat e: EtatJoueur) -> [EtapeSeance] {
        var l: [EtapeSeance] = [], reste = minutes
        func ajouter(_ x: EtapeSeance) { if x.minutes <= reste, !l.contains(x) { l.append(x); reste -= x.minutes } }
        var aLecon: Bool { l.contains { if case .lecon = $0 { true } else { false } } }
        if e.erreursDues > 0 { ajouter(.erreurs(nombre: min(e.erreursDues, max(1, minutes / 5)))) }
        if e.puzzlesDus > 0 { ajouter(.revision(nombre: min(e.puzzlesDus, max(1, minutes / 4)))) }
        if e.ouverturesDues > 0, minutes >= 10 { ajouter(.ouvertures(nombre: min(e.ouverturesDues, minutes / 3))) }
        for s in e.leconsDues.prefix(minutes >= 30 ? 3 : minutes >= 10 ? 1 : 0) { ajouter(.revoirLecon(id: s)) }
        // Les trois premiers points faibles se relaient ; une longue séance en travaille deux.
        let c = cibles(e), tete = Array(c.prefix(3)), r = tete.isEmpty ? [] : (0..<tete.count).map { tete[(e.jour + $0) % tete.count] }
        for x in r.prefix(minutes >= 45 ? 2 : 1) {
            if minutes >= 10, let s = x.lecon { ajouter(.lecon(id: s)) }
            if let t = x.theme { ajouter(.puzzles(nombre: minutes >= 20 ? 5 : 3, theme: t)) }
        }
        if !aLecon || minutes >= 45 || (e.objectif == .apprendre && minutes >= 20), let s = e.prochaineLecon { ajouter(.lecon(id: s)) }
        if minutes >= 20, let f = e.finale, e.finaleFaible || minutes >= 30 { ajouter(.finale(id: f)) }
        // Une partie complète pour finir, sauf si le joueur vise surtout les combinaisons.
        if reste >= 10, e.objectif != .tactique { ajouter(.partie(minutes: reste >= 25 ? 15 : 10)) }
        if reste >= 2 { ajouter(.puzzles(nombre: e.objectif == .tactique ? reste : min(reste, 20), theme: nil)) }
        return l
    }

    /// Après un thème mal réussi, sa leçon vient s'intercaler, une seule fois.
    public static func adapter(_ l: [EtapeSeance], apres rang: Int, reussis: Int, rates: Int, lecon: String?) -> [EtapeSeance] {
        guard l.indices.contains(rang), case .puzzles(_, .some) = l[rang], reussis + rates >= 3, rates > reussis, let s = lecon, !l.contains(.lecon(id: s)) else { return l }
        var n = l; n.insert(.lecon(id: s), at: rang + 1); return n
    }
}

/// Jours d'activité consécutifs. Un jour manqué est pardonné chaque semaine.
public enum Serie {
    /// `jours` : numéros de jours actifs (jours depuis 2001, heure locale).
    public static func longueur(_ jours: Set<Int>, aujourdhui: Int) -> Int {
        var j = jours.contains(aujourdhui) ? aujourdhui : aujourdhui - 1
        var n = 0, dernierPardon = Int.max
        while true {
            if jours.contains(j) { n += 1 }
            else if jours.contains(j - 1), n > 0, dernierPardon == .max || dernierPardon - j >= 7 { dernierPardon = j }
            else { return n }
            j -= 1
        }
    }
}
