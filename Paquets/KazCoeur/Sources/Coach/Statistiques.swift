import Foundation
import ReglesEchecs

/// Coup du joueur, réduit à ce que comptent les statistiques.
public struct CoupCompte: Sendable, Hashable {
    public var phase: PhaseJeu
    public var qualite: QualiteCoup
    /// Chances de gain perdues, en points.
    public var perte: Double
    public var arrivee: Case
    public init(phase: PhaseJeu, qualite: QualiteCoup, perte: Double, arrivee: Case) { self.phase = phase; self.qualite = qualite; self.perte = perte; self.arrivee = arrivee }
}

/// Partie du joueur, avec ou sans analyse.
public struct PartieComptee: Sendable, Hashable, Identifiable {
    public var id: String
    public var date: Date
    public var camp: Couleur
    /// 1 gagnée, ½ nulle, 0 perdue ; `nil` si elle n'est pas terminée.
    public var score: Double?
    public var adversaire: String
    public var cadence: String
    public var ouverture: String?
    /// Secondes moyennes par coup du joueur, si la partie était chronométrée.
    public var tempsParCoup: Double?
    public var precision: Double?
    /// Coups du joueur ; `nil` si la partie n'est pas analysée.
    public var coups: [CoupCompte]?
    public init(id: String, date: Date, camp: Couleur, score: Double?, adversaire: String, cadence: String, ouverture: String? = nil, tempsParCoup: Double? = nil, precision: Double? = nil, coups: [CoupCompte]? = nil) {
        self.id = id; self.date = date; self.camp = camp; self.score = score; self.adversaire = adversaire; self.cadence = cadence
        self.ouverture = ouverture; self.tempsParCoup = tempsParCoup; self.precision = precision; self.coups = coups
    }
    var fautes: Int { (coups ?? []).count { $0.qualite == .erreur || $0.qualite == .gaffe } }
}

/// Période affichée. Les durées comptent aujourd'hui.
public enum PeriodeStat: Sendable, Hashable {
    case aujourdhui, jours(Int), tout, perso(Date, Date)
    public static let proposees: [PeriodeStat] = [.aujourdhui, .jours(7), .jours(30), .jours(90), .jours(365), .tout]
    public func intervalle(_ maintenant: Date = .now, _ c: Calendar = .current) -> ClosedRange<Date> {
        let j = c.startOfDay(for: maintenant), fin = Self.finDuJour(maintenant, c)
        switch self {
        case .aujourdhui: return j...fin
        case .jours(let n): return (c.date(byAdding: .day, value: 1 - max(1, n), to: j) ?? j)...fin
        case .tout: return .distantPast ... .distantFuture
        case .perso(let a, let b): return c.startOfDay(for: min(a, b))...Self.finDuJour(max(a, b), c)
        }
    }
    static func finDuJour(_ d: Date, _ c: Calendar) -> Date {
        let j = c.startOfDay(for: d)
        return (c.date(byAdding: .day, value: 1, to: j) ?? j.addingTimeInterval(86_400)).addingTimeInterval(-0.001)
    }
}

public enum AxeStat: String, Sendable, CaseIterable, Identifiable {
    case ouverture, couleur, cadence, adversaire
    public var id: String { rawValue }
}

/// Résultats d'un ensemble de parties.
public struct Resultats: Sendable, Hashable, Identifiable {
    public var id: String { nom }
    public var nom: String
    public var gagnees = 0
    public var nulles = 0
    public var perdues = 0
    /// Moyenne des parties analysées.
    public var precision: Double?
    public var analysees = 0
    public var parties: Int { gagnees + nulles + perdues }
    /// De 0 à 1.
    public var taux: Double? { parties == 0 ? nil : (Double(gagnees) + Double(nulles) / 2) / Double(parties) }

    public init(nom: String, _ l: [PartieComptee]) {
        self.nom = nom
        for p in l { switch p.score { case 1: gagnees += 1; case 0: perdues += 1; case .some: nulles += 1; case nil: break } }
        let x = l.compactMap(\.precision)
        analysees = x.count
        precision = x.isEmpty ? nil : x.reduce(0, +) / Double(x.count)
    }
}

public struct Statistiques: Sendable {
    /// En dessous, un chiffre est montré avec un avertissement.
    public static let minimumParties = 5
    public let parties: [PartieComptee]
    public let total: Resultats

    public init(_ l: [PartieComptee], periode: PeriodeStat = .tout, maintenant: Date = .now, calendrier: Calendar = .current) {
        let i = periode.intervalle(maintenant, calendrier)
        parties = l.filter { i.contains($0.date) }.sorted { ($0.date, $0.id) < ($1.date, $1.id) }
        total = Resultats(nom: "", parties)
    }
    public var analysees: [PartieComptee] { parties.filter { $0.coups != nil } }
    private var coups: [CoupCompte] { parties.flatMap { $0.coups ?? [] } }

    /// Erreurs et gaffes, en moyenne par partie analysée.
    public var erreursParPartie: Double? { let a = analysees; return a.isEmpty ? nil : Double(a.reduce(0) { $0 + $1.fautes }) / Double(a.count) }
    public func nombre(_ q: QualiteCoup) -> Int { coups.count { $0.qualite == q } }
    public var tempsParCoup: Double? { let t = parties.compactMap(\.tempsParCoup); return t.isEmpty ? nil : t.reduce(0, +) / Double(t.count) }

    /// Groupes du plus joué au moins joué.
    public func groupes(_ a: AxeStat) -> [Resultats] {
        let g = Dictionary(grouping: parties.filter { $0.score != nil }) { p -> String? in
            switch a { case .ouverture: p.ouverture; case .couleur: p.camp == .blanc ? "Blancs" : "Noirs"; case .cadence: p.cadence; case .adversaire: p.adversaire }
        }
        return g.compactMap { k, v in k.map { Resultats(nom: $0, v) } }.sorted { ($0.parties, $1.nom) > ($1.parties, $0.nom) }
    }

    public struct Phase: Sendable, Hashable, Identifiable {
        public var id: PhaseJeu { phase }
        public var phase: PhaseJeu
        public var coups: Int
        /// Précision moyenne des coups, de 0 à 100.
        public var precision: Double
        public var fautes: Int
    }
    /// Coups de théorie et coups forcés exclus : ils ne disent rien du joueur.
    public var phases: [Phase] {
        PhaseJeu.allCases.compactMap { f in
            let l = coups.filter { $0.phase == f && $0.qualite != .theorie && $0.qualite != .force }
            return l.isEmpty ? nil : Phase(phase: f, coups: l.count, precision: l.reduce(0) { $0 + Precision.coup(perte: $1.perte) } / Double(l.count), fautes: l.count { $0.qualite == .erreur || $0.qualite == .gaffe })
        }
    }

    public enum Carte: String, Sendable, CaseIterable, Identifiable { case coups, fautes; public var id: String { rawValue } }
    /// Nombre de coups, ou d'erreurs et gaffes, arrivés sur chaque case.
    public func cases(_ c: Carte) -> [Case: Int] {
        coups.reduce(into: [:]) { if c == .coups || $1.qualite == .erreur || $1.qualite == .gaffe { $0[$1.arrivee, default: 0] += 1 } }
    }

    public struct Point: Sendable, Hashable, Identifiable {
        public var id: String
        public var date: Date
        public var valeur: Double
        /// Moyenne des cinq dernières parties.
        public var moyenne: Double
    }
    public var courbePrecision: [Point] { Self.courbe(parties.compactMap { p in p.precision.map { (p.id, p.date, $0) } }) }
    /// Erreurs et gaffes pour quarante coups : une longue partie n'est pas pénalisée.
    public var courbeFautes: [Point] { Self.courbe(analysees.filter { ($0.coups?.count ?? 0) >= 10 }.map { ($0.id, $0.date, 40 * Double($0.fautes) / Double($0.coups!.count)) }) }
    private static func courbe(_ l: [(String, Date, Double)]) -> [Point] {
        return l.enumerated().map { i, x in
            let f = l[max(0, i - 4)...i]
            return Point(id: x.0, date: x.1, valeur: x.2, moyenne: f.reduce(0) { $0 + $1.2 } / Double(f.count))
        }
    }

    /// La plus précise des victoires ; à défaut, des autres parties d'au moins dix coups.
    public var meilleure: PartieComptee? {
        let l = analysees.filter { $0.precision != nil && ($0.coups?.count ?? 0) >= 10 }
        return (l.contains { $0.score == 1 } ? l.filter { $0.score == 1 } : l).max { ($0.precision!, $0.date) < ($1.precision!, $1.date) }
    }
}
