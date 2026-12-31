import Foundation
import Testing
@testable import ReglesEchecs

struct PenduleTests {
    @Test func decompteEtIncrement() {
        let t = 0.0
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
    @Test(arguments: Cadence.proposees + [.init(secondes: 37, increment: 7)]) func refuseUnCoupTardif(_ c: Cadence) {
        var p = Pendule(c)
        p.demarrer(.blanc, a: 0)
        let limite = Double(c.secondes)
        let juste = p.coupJoue(par: .blanc, a: limite - 0.05)
        #expect(juste)
        #expect(abs(p.restant(.blanc, a: limite) - 0.05 - Double(c.increment)) < 1e-6)
        // L'adversaire laisse tomber son temps : ni incrément, ni changement de camp.
        let accepte = p.coupJoue(par: .noir, a: 3 * limite)
        #expect(!accepte && p.tombee(a: 3 * limite) == .noir && p.restant(.noir, a: 3 * limite) == 0 && p.historique.count == 1)
        let exact = p.coupJoue(par: .noir, a: 0)
        #expect(!exact, "un temps écoulé le reste")
    }
    @Test func limiteExacte() {
        var p = Pendule(.init(minutes: 1, increment: 5))
        p.demarrer(.noir, a: 10)
        let accepte = p.coupJoue(par: .noir, a: 70)
        #expect(!accepte && p.restant(.noir, a: 70) == 0)
    }
    @Test func reprisesRendentLesTemps() {
        var p = Pendule(.init(minutes: 5, increment: 3))
        p.demarrer(.blanc, a: 0)
        p.coupJoue(par: .blanc, a: 10); p.coupJoue(par: .noir, a: 30); p.coupJoue(par: .blanc, a: 35)
        #expect(p.restant(.blanc, a: 35) == 291 && p.restant(.noir, a: 35) == 283)
        p.annuler(1, a: 40)
        #expect(p.actif == nil && p.restant(.blanc, a: 99) == 288 && p.restant(.noir, a: 99) == 283)
        p.annuler(2, a: 100)
        #expect(p.historique.isEmpty && p.restant(.blanc, a: 0) == 290 && p.restant(.noir, a: 0) == 300)
    }
    @Test func relueArretee() throws {
        var p = Pendule(.init(minutes: 3))
        p.demarrer(.blanc); p.coupJoue(par: .blanc)
        let q = try JSONDecoder().decode(Pendule.self, from: JSONEncoder().encode(p))
        #expect(q.actif == nil && q.restant(.noir) > 179 && q.historique.count == 1)
        // Sauvegarde de la version 1.0.0, sans historique.
        let ancienne = #"{"cadence":{"secondes":180,"increment":2},"restants":[120.5,98]}"#
        #expect(try JSONDecoder().decode(Pendule.self, from: Data(ancienne.utf8)).restant(.blanc) == 120.5)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(Pendule.self, from: Data(#"{"cadence":{"secondes":180,"increment":2},"restants":[120.5]}"#.utf8)) }
    }
}
