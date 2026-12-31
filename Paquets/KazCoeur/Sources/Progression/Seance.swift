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
        case .puzzles(let n, _): max(2, n)
        case .ouvertures(let n): max(2, n / 3 + 1)
        case .finale: 5
        case .partie(let m): m
        }
    }
}

/// Ce que l'app sait du joueur au moment de composer sa séance.
public struct EtatJoueur: Sendable {
    public var themes: [BilanTheme] = []
    public var erreursDues = 0
    public var puzzlesDus = 0
    public var ouverturesDues = 0
    public var prochaineLecon: String?
    /// Leçon liée à chaque thème, si elle n'est pas encore terminée.
    public var leconsDesThemes: [String: String] = [:]
    /// Finale la moins maîtrisée.
    public var finale: String?
    /// Perte moyenne en finale nettement supérieure aux autres phases.
    public var finaleFaible = false
    public init() {}
}

public enum Planificateur {
    /// Point faible : le thème au taux le plus bas, avec au moins quatre essais et moins de 65 % de réussite.
    public static func pointFaible(_ t: [BilanTheme]) -> BilanTheme? {
        t.filter { $0.total >= 4 && $0.taux < 0.65 }.min { ($0.taux, -$0.total, $0.theme) < ($1.taux, -$1.total, $1.theme) }
    }

    /// Compose une séance de `minutes` (10, 20 ou 30) : d'abord les révisions dues, ensuite le point faible, enfin du neuf.
    public static func composer(minutes: Int, etat e: EtatJoueur) -> [EtapeSeance] {
        var l: [EtapeSeance] = [], reste = minutes
        func ajouter(_ x: EtapeSeance) { if x.minutes <= reste { l.append(x); reste -= x.minutes } }
        if e.erreursDues > 0 { ajouter(.erreurs(nombre: min(e.erreursDues, minutes / 5))) }
        if e.puzzlesDus > 0 { ajouter(.revision(nombre: min(e.puzzlesDus, minutes / 4))) }
        if e.ouverturesDues > 0 { ajouter(.ouvertures(nombre: min(e.ouverturesDues, minutes / 3))) }
        let faible = pointFaible(e.themes)
        if let f = faible {
            if let c = e.leconsDesThemes[f.theme] { ajouter(.lecon(id: c)) }
            ajouter(.puzzles(nombre: minutes >= 20 ? 5 : 3, theme: f.theme))
        }
        if !l.contains(where: { if case .lecon = $0 { true } else { false } }), let c = e.prochaineLecon { ajouter(.lecon(id: c)) }
        if minutes >= 20, let f = e.finale, e.finaleFaible || minutes >= 30 { ajouter(.finale(id: f)) }
        if reste >= 10 { ajouter(.partie(minutes: 10)) }
        if reste >= 2 { ajouter(.puzzles(nombre: reste, theme: nil)) }
        return l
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
