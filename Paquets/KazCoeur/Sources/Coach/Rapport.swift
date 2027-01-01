import Foundation
import ReglesEchecs

/// Ce que l'app a enregistré pour un jour.
public struct JourCompte: Sendable, Hashable {
    public var date: Date
    public var minutes: Double
    public var puzzles: Int
    public var lecons: Int
    public var parties: Int
    public init(date: Date, minutes: Double, puzzles: Int, lecons: Int, parties: Int) { self.date = date; self.minutes = minutes; self.puzzles = puzzles; self.lecons = lecons; self.parties = parties }
    var actif: Bool { puzzles + lecons + parties > 0 || minutes >= 1 }
}

/// Bilan d'une semaine, du lundi au dimanche, calculé sur l'iPhone.
public struct RapportHebdo: Sendable {
    public enum Objectif: Sendable, Hashable {
        /// Jours d'entraînement à atteindre.
        case regularite(Int)
        case corriger(Faiblesse)
        /// Erreurs et gaffes par partie à ne pas dépasser.
        case fautes(Double)
        case progresser(Competence)
        case analyser
    }
    public struct Ouverture: Sendable, Hashable { public var nom: String; public var parties: Int; public var taux: Double }

    public var semaine: ClosedRange<Date>
    public var minutes = 0.0
    public var joursActifs = 0
    public var puzzles = 0
    public var puzzlesReussis = 0
    public var lecons = 0
    public var statistiques: Statistiques
    public var precedentes: Statistiques
    /// Classement en puzzles au début et à la fin de la semaine.
    public var classement: (avant: Double, apres: Double)?
    public var forts: [Competence] = []
    public var faibles: [Competence] = []
    /// Partie la plus précise de la semaine.
    public var meilleure: PartieComptee? { statistiques.meilleure }
    public var ouverture: Ouverture?
    public var objectif: Objectif
    public var estVide: Bool { joursActifs == 0 && statistiques.parties.isEmpty }

    /// Semaine contenant `d`, décalée de `n` semaines.
    public static func semaine(_ d: Date, decalage n: Int = 0, _ c: Calendar = .current) -> ClosedRange<Date> {
        var k = c; k.firstWeekday = 2
        let debut = k.dateInterval(of: .weekOfYear, for: d)?.start ?? k.startOfDay(for: d)
        let a = k.date(byAdding: .day, value: 7 * n, to: debut) ?? debut
        return a...PeriodeStat.finDuJour(k.date(byAdding: .day, value: 6, to: a) ?? a, k)
    }

    /// - puzzles: date, réussite et classement du joueur après chaque puzzle, dans l'ordre.
    public init(semaine s: ClosedRange<Date>, parties: [PartieComptee], jours: [JourCompte], puzzles p: [(date: Date, reussi: Bool, classement: Double?)], competences: [ScoreCompetence], habitudes: [Habitude], calendrier c: Calendar = .current) {
        semaine = s
        statistiques = Statistiques(parties, periode: .perso(s.lowerBound, s.upperBound), calendrier: c)
        let v = Self.semaine(s.lowerBound, decalage: -1, c)
        precedentes = Statistiques(parties, periode: .perso(v.lowerBound, v.upperBound), calendrier: c)
        for j in jours where s.contains(j.date) { minutes += j.minutes; lecons += j.lecons; joursActifs += j.actif ? 1 : 0 }
        let faits = p.filter { s.contains($0.date) }
        puzzles = faits.count; puzzlesReussis = faits.count { $0.reussi }
        let fin = faits.last { $0.classement != nil }?.classement
        if let fin, let d = p.last(where: { $0.date < s.lowerBound && $0.classement != nil })?.classement ?? faits.first(where: { $0.classement != nil })?.classement { classement = (d, fin) }
        // Un point fort ou faible n'est cité que si la mesure est assez sûre.
        let surs = competences.filter { $0.score != nil && $0.confiance >= 0.3 }.sorted { ($0.score!, $0.competence.rawValue) < ($1.score!, $1.competence.rawValue) }
        faibles = surs.filter { $0.score! < 55 }.prefix(3).map(\.competence)
        forts = surs.reversed().filter { $0.score! >= 65 }.prefix(3).map(\.competence)
        // Ouverture la moins rentable : la semaine d'abord, puis tout l'historique.
        func choisir(_ x: Statistiques, _ n: Int) -> Ouverture? {
            x.groupes(.ouverture).filter { $0.parties >= n && ($0.taux ?? 1) < 0.5 }.min { ($0.taux!, $1.parties) < ($1.taux!, $0.parties) }.map { Ouverture(nom: $0.nom, parties: $0.parties, taux: $0.taux!) }
        }
        ouverture = choisir(statistiques, 2) ?? choisir(Statistiques(parties.filter { $0.date <= s.upperBound }), 3)
        if joursActifs < 3 { objectif = .regularite(max(3, joursActifs + 1)) }
        else if let h = habitudes.first(where: \.estRecurrente) { objectif = .corriger(h.faiblesse) }
        else if let e = statistiques.erreursParPartie, e >= 1.5 { objectif = .fautes(max(1, (e - 0.5).rounded(.down))) }
        else if let f = faibles.first { objectif = .progresser(f) }
        else if statistiques.parties.count > statistiques.analysees.count || statistiques.parties.isEmpty { objectif = .analyser }
        else { objectif = .regularite(min(7, joursActifs + 1)) }
    }
}
