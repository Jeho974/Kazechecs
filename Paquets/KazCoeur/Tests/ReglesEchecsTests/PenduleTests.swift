import Foundation
import Testing
@testable import ReglesEchecs

struct PenduleTests {
    @Test func decompteEtIncrement() {
        let t = Date(timeIntervalSinceReferenceDate: 0)
        var p = Pendule(.init(minutes: 3, increment: 2))
        p.demarrer(.blanc, a: t)
        #expect(p.restant(.blanc, a: t + 10) == 170)
        p.coupJoue(par: .blanc, a: t + 10)
        #expect(p.restant(.blanc, a: t + 50) == 172)
        #expect(p.restant(.noir, a: t + 50) == 140)
        p.suspendre(a: t + 50)
        #expect(p.restant(.noir, a: t + 5000) == 140 && p.tombee(a: t + 5000) == nil)
        p.demarrer(.noir, a: t + 5000)
        #expect(p.tombee(a: t + 5139) == nil)
        #expect(p.tombee(a: t + 5141) == .noir)
        #expect(p.restant(.noir, a: t + 6000) == 0)
    }
    @Test func textes() {
        #expect(Pendule.texte(272) == "4:32")
        #expect(Pendule.texte(9.46) == "0:09,4")
        #expect(Pendule.texte(3725) == "1:02:05")
        #expect(Cadence(minutes: 1).categorie == .bullet)
        #expect(Cadence(minutes: 3, increment: 2).categorie == .blitz)
        #expect(Cadence(minutes: 10).categorie == .rapide)
        #expect(Cadence(minutes: 30).categorie == .classique)
        #expect(Cadence(secondes: 30).texte == "30 s + 0" && Cadence(secondes: 90, increment: 1).texte == "1:30 + 1")
    }
}
