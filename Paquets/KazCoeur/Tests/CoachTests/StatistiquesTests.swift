import Coach
import Foundation
import ReglesEchecs
import Testing

@Suite struct StatistiquesTests {
    let c: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Indian/Reunion")!; return c }()
    func jour(_ j: Int, _ h: Int = 12) -> Date { c.date(from: DateComponents(year: 2026, month: 12, day: j, hour: h))! }
    func partie(_ id: String, _ d: Date, _ s: Double?, camp: Couleur = .blanc, ouverture: String? = nil, precision: Double? = nil, coups: [CoupCompte]? = nil) -> PartieComptee {
        PartieComptee(id: id, date: d, camp: camp, score: s, adversaire: "Maéva", cadence: "rapide", ouverture: ouverture, precision: precision, coups: coups)
    }

    @Test func periodes() {
        let m = jour(31, 23), l = [partie("a", jour(31, 0), 1), partie("b", jour(30, 23), 0), partie("c", jour(25, 0), 1), partie("d", jour(24, 23), 1), partie("e", jour(1), 0.5)]
        func n(_ p: PeriodeStat) -> [String] { Statistiques(l, periode: p, maintenant: m, calendrier: c).parties.map(\.id) }
        #expect(n(.aujourdhui) == ["a"])
        #expect(n(.jours(7)) == ["c", "b", "a"])
        #expect(n(.jours(30)) == ["d", "c", "b", "a"])
        #expect(n(.tout).count == 5)
        #expect(n(.perso(jour(30), jour(24))) == ["d", "c", "b"])
    }
    @Test func resultatsEtGroupes() {
        let l = [partie("a", jour(1), 1, ouverture: "Italienne", precision: 80), partie("b", jour(2), 0.5, camp: .noir, ouverture: "Italienne", precision: 60), partie("c", jour(3), 0), partie("d", jour(4), nil)]
        let s = Statistiques(l)
        #expect((s.total.gagnees, s.total.nulles, s.total.perdues) == (1, 1, 1))
        #expect(s.total.taux == 0.5); #expect(s.total.precision == 70); #expect(s.total.analysees == 2)
        #expect(s.groupes(.ouverture).map(\.nom) == ["Italienne"])
        #expect(s.groupes(.couleur).map(\.parties) == [2, 1])
        #expect(s.erreursParPartie == nil)
        #expect(Statistiques([]).total.taux == nil)
    }
    @Test func coupsPhasesEtCases() {
        let e4 = Case("e4")!, d5 = Case("d5")!
        let k = [CoupCompte(phase: .ouverture, qualite: .theorie, perte: 0, arrivee: e4), .init(phase: .milieu, qualite: .meilleur, perte: 0, arrivee: d5), .init(phase: .milieu, qualite: .gaffe, perte: 40, arrivee: d5), .init(phase: .milieu, qualite: .erreur, perte: 17, arrivee: e4)]
        let s = Statistiques([partie("a", jour(1), 1, precision: 70, coups: k), partie("b", jour(2), 1, precision: 90, coups: [])])
        #expect(s.erreursParPartie == 1); #expect(s.nombre(.gaffe) == 1)
        #expect(s.phases.map(\.phase) == [.milieu]); #expect(s.phases[0].coups == 3); #expect(s.phases[0].fautes == 2)
        #expect(s.cases(.coups) == [e4: 2, d5: 2]); #expect(s.cases(.fautes) == [e4: 1, d5: 1])
        #expect(s.courbePrecision.map(\.moyenne) == [70, 80])
        // Moins de dix coups : trop peu pour une moyenne honnête.
        #expect(s.courbeFautes.isEmpty)
        let bon = CoupCompte(phase: .milieu, qualite: .bon, perte: 0, arrivee: e4), gaffe = CoupCompte(phase: .milieu, qualite: .gaffe, perte: 40, arrivee: e4)
        let longues = (0..<2).map { i in PartieComptee(id: "l\(i)", date: Date(timeIntervalSinceReferenceDate: Double(i) * 1000), camp: .blanc, score: 1, adversaire: "", cadence: "", ouverture: nil, tempsParCoup: nil, precision: 80, coups: Array(repeating: bon, count: 18 + i) + Array(repeating: gaffe, count: 2 - i)) }
        #expect(Statistiques(longues, periode: .tout).courbeFautes.map(\.valeur) == [4, 2])
        // Trop courtes pour être « la meilleure partie ».
        #expect(s.meilleure == nil)
    }
}

@Suite struct RapportTests {
    let c: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Indian/Reunion")!; return c }()
    func jour(_ j: Int, _ h: Int = 12) -> Date { c.date(from: DateComponents(year: 2026, month: 12, day: j, hour: h))! }

    @Test func semaineDuLundiAuDimanche() {
        // Jeudi 31 décembre 2026 : la semaine va du lundi 28 au dimanche 3 janvier.
        let s = RapportHebdo.semaine(jour(31), c)
        #expect(s.lowerBound == jour(28, 0)); #expect(s.contains(c.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 23))!))
        #expect(!s.contains(c.date(from: DateComponents(year: 2027, month: 1, day: 4))!))
        #expect(RapportHebdo.semaine(jour(28, 0), decalage: -1, c).lowerBound == jour(21, 0))
        #expect(RapportHebdo.semaine(jour(27, 23), c).lowerBound == jour(21, 0))
    }
    @Test func contenu() {
        let k = (0..<12).map { i in CoupCompte(phase: .milieu, qualite: i < 3 ? .gaffe : .bon, perte: i < 3 ? 30 : 3, arrivee: Case("e4")!) }
        let l = (0..<4).map { i in PartieComptee(id: "\(i)", date: jour(22 + i), camp: .blanc, score: i == 3 ? 1 : 0, adversaire: "Lina", cadence: "rapide", ouverture: "Sicilienne", precision: 60 + Double(i), coups: k) }
        let j = [20, 21, 22, 23].map { JourCompte(date: jour($0), minutes: 10, puzzles: 1, lecons: 0, parties: 1) }
        let p = [(jour(20), true, 1000.0 as Double?), (jour(21), true, 1010), (jour(23), false, nil), (jour(24), true, 1030), (jour(29), true, 1040)].map { (date: $0.0, reussi: $0.1, classement: $0.2) }
        let r = RapportHebdo(semaine: RapportHebdo.semaine(jour(24), c), parties: l, jours: j, puzzles: p, competences: [], habitudes: [], calendrier: c)
        #expect(r.minutes == 30); #expect(r.joursActifs == 3); #expect((r.puzzles, r.puzzlesReussis) == (3, 2))
        #expect(r.classement?.avant == 1000); #expect(r.classement?.apres == 1030)
        #expect(r.meilleure?.id == "3"); #expect(r.ouverture?.nom == "Sicilienne"); #expect(r.ouverture?.parties == 4); #expect(r.ouverture?.taux == 0.25)
        #expect(r.objectif == .fautes(2)); #expect(r.precedentes.parties.isEmpty)
    }
    @Test func semaineVide() {
        let r = RapportHebdo(semaine: RapportHebdo.semaine(jour(24), c), parties: [], jours: [], puzzles: [], competences: ProfilCompetences.calculer([]), habitudes: [], calendrier: c)
        #expect(r.estVide); #expect(r.forts.isEmpty && r.faibles.isEmpty && r.classement == nil && r.meilleure == nil && r.ouverture == nil)
        #expect(r.objectif == .regularite(3))
    }
}
