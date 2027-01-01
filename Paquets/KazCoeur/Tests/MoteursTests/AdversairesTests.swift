import Foundation
import ReglesEchecs
import Testing
@testable import Moteurs

struct AdversairesTests {
    @Test func repertoiresLegauxEtDistincts() {
        #expect(Adversaire.tous.count == 12)
        #expect(Set(Adversaire.tous.map(\.id)).count == 12)
        #expect(Set(Adversaire.tous.map(\.style)).count == 12 && Set(Adversaire.tous.map(\.repertoire)).count == 12)
        for a in Adversaire.tous {
            for l in a.repertoire {
                let m = l.split(separator: " ").map(String.init)
                #expect(m[0] == "b" || m[0] == "n")
                #expect(Partie(coupsUCI: Array(m.dropFirst())) != nil, "\(a.nom) : \(l)")
                // La ligne se termine par un coup de l'adversaire concerné.
                #expect((m.count - 1) % 2 == (m[0] == "b" ? 1 : 0), "\(a.nom) : \(l)")
            }
        }
    }
    @Test func suitLeRepertoire() {
        var h = SystemRandomNumberGenerator()
        let tipaul = Adversaire.tous.first { $0.id == "tipaul" }!
        #expect(tipaul.coupDeRepertoire(Partie(), hasard: &h) == Coup(uci: "e2e4"))
        #expect(tipaul.coupDeRepertoire(Partie(coupsUCI: ["e2e4", "c7c5"])!, hasard: &h) == Coup(uci: "f1c4"))
        #expect(tipaul.coupDeRepertoire(Partie(coupsUCI: ["e2e4", "a7a6"])!, hasard: &h) == nil)
        #expect(tipaul.coupDeRepertoire(Partie(coupsUCI: ["d2d4"])!, hasard: &h) == Coup(uci: "e7e5"))
    }
    @Test func styleModuleSansExces() throws {
        let p = try Position(fen: "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 0 1")
        let a = StyleJeu(attaque: 1), d = StyleJeu(attaque: -1)
        let mat = Coup(uci: "f3f7")!
        #expect(a.poids(mat, dans: p) > 1 && d.poids(mat, dans: p) < 1)
        for c in p.coupsLegaux() { #expect((0.24...4.01).contains(a.poids(c, dans: p))) }
    }
    @Test func reflexionRespecteLaPendule() {
        var h = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let d = Reflexion.duree(numeroCoup: 20, evidence: 0.1, restant: .seconds(6), hasard: &h)
            #expect(d <= .milliseconds(200) && d >= .milliseconds(90))
        }
    }
}

struct ProfilsTests {
    @Test func charge() {
        for c in [1, 2, 4, 6, 8, 10] {
            let l = ProfilCalcul.allCases.map { $0.reglages(coeurs: c, memoire: 8_000_000_000) }
            #expect(l.allSatisfy { $0.threads >= 1 && $0.threads <= c } && l.map(\.threads) == l.map(\.threads).sorted() && l.map(\.hachage) == l.map(\.hachage).sorted())
        }
        #expect(ProfilCalcul.performance.reglages(coeurs: 6, memoire: 4_000_000_000).hachage == 96)
        #expect(ProfilCalcul.performance.reglages(coeurs: 6, memoire: 8_000_000_000).adaptes(chaleur: .critique, economie: false).threads == 1)
    }
}
