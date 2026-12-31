import Foundation
import Progression
import ReglesEchecs
import Testing
@testable import KazEchecs

/// Pendule, reprises et sauvegarde automatique, avec une horloge simulée.
@Suite(.serialized) @MainActor struct SessionTests {
    private final class Horloge { var t = 0.0 }
    private func session(_ c: Cadence?, coach: Bool = false) -> (SessionPartie, Horloge) {
        let h = Horloge(), s = SessionPartie(.init(cadence: c, coach: coach))
        s.horloge = { h.t }
        return (s, h)
    }
    private func coup(_ s: String) -> Coup { Coup(uci: s)! }
    private func attendre(_ f: () -> Bool) async throws {
        for _ in 0..<600 where !f() { try await Task.sleep(for: .milliseconds(50)) }
        #expect(f())
    }

    @Test func coupApresLaChute() {
        let (s, h) = session(.init(minutes: 1, increment: 10))
        s.jouer(coup("e2e4"))
        h.t = 60.01
        // Le contrôle périodique n'est pas encore passé : le coup est refusé quand même.
        s.jouer(coup("e7e5"))
        #expect(s.partie.coups.count == 1 && s.fin?.raison == .temps && s.fin?.resultat == .blancs)
        #expect(s.pendule?.restant(.noir, a: h.t) == 0, "pas d'incrément après la chute")
        #expect(SessionPartie.sauvegardee() == nil)
    }
    @Test func dernierInstant() {
        let (s, h) = session(.init(minutes: 1, increment: 10))
        s.jouer(coup("e2e4"))
        h.t = 59.95
        s.jouer(coup("e7e5"))
        #expect(s.partie.coups.count == 2 && s.fin == nil && abs((s.pendule?.restant(.noir, a: h.t) ?? 0) - 10.05) < 0.001)
        // Suspendue, la pendule n'avance pas ; la partie se reprend à l'identique.
        s.suspendre()
        h.t = 10_000
        let r = SessionPartie(SessionPartie.sauvegardee()!)
        #expect(r.partie == s.partie && r.id == s.id && r.pendule?.restant(.blanc) == 70)
        SessionPartie.effacerSauvegarde()
    }
    @Test func reprendreTousLesCoups() async throws {
        let (s, h) = session(.init(minutes: 5), coach: true)
        s.jouer(coup("e2e4"))
        try await attendre { !s.verifie }
        #expect(s.partie.coups.count == 1 && SessionPartie.sauvegardee()?.partie.coups.count == 1)
        h.t = 30
        s.reprendre()
        #expect(s.partie.coups.isEmpty && s.pendule?.actif == nil && s.pendule?.restant(.noir) == 300)
        #expect(SessionPartie.sauvegardee() == nil, "un coup repris ne revient pas")
        s.suspendre()
        #expect(SessionPartie.sauvegardee() == nil)
    }
    @Test func laSauvegardeDUneAutrePartieReste() async throws {
        let (a, _) = session(nil, coach: true), (b, _) = session(nil)
        a.jouer(coup("e2e4"))
        try await attendre { !a.verifie }
        b.jouer(coup("d2d4"))
        a.reprendre()
        #expect(SessionPartie.sauvegardee()?.id == b.id)
        SessionPartie.effacerSauvegarde()
    }
    /// Quitter pendant un contrôle du coach, puis jouer un autre coup : seul le nouveau compte.
    @Test func reponseTardiveDuCoach() async throws {
        let (s, _) = session(.init(minutes: 5), coach: true)
        s.jouer(coup("e2e4"))
        #expect(s.verifie && s.pendule?.actif == nil)
        s.suspendre()
        s.activer()
        s.jouer(coup("d2d4"))
        try await attendre { !s.verifie && !s.partie.coups.isEmpty }
        try await Task.sleep(for: .milliseconds(500))
        #expect(s.partie.coups.map(\.uci) == ["d2d4"])
        s.suspendre()
        SessionPartie.effacerSauvegarde()
    }
    /// Le temps de calcul du coach n'est pas décompté.
    @Test func leCoachNeCoutePasDeTemps() async throws {
        let (s, h) = session(.init(minutes: 1), coach: true)
        s.jouer(coup("e2e4"))
        try await attendre { !s.verifie }
        h.t = 20
        s.jouer(coup("e7e5"))
        #expect(s.verifie)
        h.t = 500
        try await attendre { !s.verifie }
        #expect(s.partie.coups.count == 2 && s.fin == nil && s.pendule?.restant(.noir, a: h.t) == 40)
        SessionPartie.effacerSauvegarde()
    }
    @Test func natureDesParties() {
        #expect(SessionPartie(.init(adversaire: "maeva")).nature == .classee)
        #expect(SessionPartie(.init(adversaire: "maeva", coach: true)).nature == .entrainement)
        #expect(SessionPartie(.init(adversaire: "maeva", fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")).nature == .position)
        #expect(SessionPartie(.init()).nature == .libre)
    }
}
