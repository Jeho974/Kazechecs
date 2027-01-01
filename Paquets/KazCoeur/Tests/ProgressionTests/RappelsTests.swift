import Foundation
import Progression
import Testing

@Suite struct RappelsTests {
    let c: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Indian/Reunion")!; return c }()
    /// Jeudi 31 décembre 2026, 10 h à La Réunion.
    var maintenant: Date { c.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 10))! }
    func prevoir(_ r: [TypeRappel: ReglageRappel], _ e: EtatRappels = .init()) -> [RappelPrevu] { PlanRappels.prevoir(r, etat: e, maintenant: maintenant, calendrier: c) }

    @Test func rienSansAccord() {
        #expect(prevoir([:]).isEmpty)
        #expect(prevoir(Dictionary(uniqueKeysWithValues: TypeRappel.allCases.map { ($0, .parDefaut($0)) })).isEmpty)
    }
    @Test func heureLocaleEtJours() {
        let l = prevoir([.entrainement: .init(actif: true, heure: 18, minute: 30, jours: [4, 6])])
        #expect(l.map { $0.composants.day } == [31, 2, 7, 9]); #expect(l.allSatisfy { $0.composants.hour == 18 && $0.composants.minute == 30 && $0.composants.timeZone == nil })
        #expect(l[0].date == c.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18, minute: 30)))
        // Heure déjà passée : le premier rappel est demain.
        #expect(prevoir([.puzzle: .init(actif: true, heure: 8)]).first?.composants.day == 1)
        // Le rapport, un lundi.
        #expect(prevoir([.rapport: .init(actif: true, heure: 9, jours: [1])]).map { $0.composants.day } == [4, 11])
    }
    @Test func chaqueRappelDitVrai() {
        let e = EtatRappels(echeances: [maintenant - 60, maintenant + 86400, maintenant + 5 * 86400], puzzleFait: true, objectif: 5, faits: 3, actifAujourdhui: true)
        #expect(prevoir([.revisions: .init(actif: true, heure: 12)], e).prefix(6).map(\.nombre) == [1, 2, 2, 2, 2, 3])
        #expect(prevoir([.revisions: .init(actif: true, heure: 12)]).isEmpty, "aucune révision : aucun rappel")
        #expect(prevoir([.objectif: .init(actif: true, heure: 20)], e).prefix(2).map(\.nombre) == [2, 5])
        var f = e; f.faits = 5
        #expect(prevoir([.objectif: .init(actif: true, heure: 20)], f).first?.composants.day == 1)
        #expect(prevoir([.puzzle: .init(actif: true, heure: 12)], e).first?.composants.day == 1)
        #expect(prevoir([.entrainement: .init(actif: true, heure: 12)], e).first?.composants.day == 1)
    }
    @Test func sousLaLimiteDIOS() {
        let l = prevoir(Dictionary(uniqueKeysWithValues: TypeRappel.allCases.map { ($0, ReglageRappel(actif: true, heure: 21)) }), .init(echeances: [maintenant]))
        #expect(l.count == PlanRappels.maximum && Set(l.map(\.id)).count == l.count)
        #expect(prevoir([.puzzle: .init(actif: true, heure: 24)]).isEmpty)
    }
}
