import Coach
import Foundation
import ReglesEchecs
import Testing
@testable import KazEchecs

/// « Mon Coach » avec le vrai moteur de l'app.
@Suite(.serialized) @MainActor struct MonCoachTests {
    private func attendre(_ s: SessionCoach) async throws { for _ in 0..<1200 where s.enCours { try await Task.sleep(for: .milliseconds(50)) } }

    @Test func questionPuisVariante() async throws {
        let s = SessionCoach(.init(fen: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"))
        s.demander("Que dois-je jouer ?"); try await attendre(s)
        let r = try #require(s.messages.last?.reponse)
        #expect(r.texte == "Td8# : c'est mat !" && s.montre == r && !s.estAilleurs)
        s.avancer(a: 1); #expect(s.position.estMat && s.estAilleurs && s.dernier == Coup(uci: "d1d8"))
        s.avancer(a: 9); #expect(s.rang == 1)
        s.revenir(); #expect(s.position.fen == "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")
        // Jouer une pièce change la position étudiée.
        s.jouer(Coup(uci: "g2g3")!); #expect(s.depart.trait == .noir)
        s.jouer(Coup(uci: "g3g4")!); #expect(s.depart.trait == .noir, "coup illégal ignoré")
        #expect(!s.suggestions.contains("Que dois-je jouer ?"), "question déjà posée")
        s.effacer(); #expect(s.messages.isEmpty)
    }
    @Test func revisionAjouteeUneFois() throws {
        let m = try Magasin.essai(), c = Coup(uci: "e2e4")!, r = ReponseConversation(texte: "", source: .regles, depart: .initiale)
        #expect(SessionCoach.reviser(r, c, dans: m) && !SessionCoach.reviser(r, c, dans: m) && m.cartes.count == 1)
        #expect(m.cartes.values.first?.estCoherente == true)
        #expect(!SessionCoach.reviser(r, Coup(uci: "e2e5")!, dans: m))
    }
    @Test func historiqueFacultatif() {
        let avant = (HistoriqueCoach.fichier, HistoriqueCoach.actif)
        HistoriqueCoach.fichier = .temporaryDirectory.appending(path: "conversation-\(UUID()).json")
        defer { HistoriqueCoach.actif = false; HistoriqueCoach.fichier = avant.0; HistoriqueCoach.actif = avant.1 }
        let r = ReponseConversation(texte: "a", source: .stockfish(profondeur: 12), depart: .initiale, variante: [Coup(uci: "e2e4")!])
        HistoriqueCoach.actif = false; HistoriqueCoach.ajouter("q", r); #expect(!FileManager.default.fileExists(atPath: HistoriqueCoach.fichier.path), "rien sans accord")
        HistoriqueCoach.actif = true
        for i in 0..<60 { HistoriqueCoach.ajouter("q\(i)", r) }
        #expect(HistoriqueCoach.lire().count == HistoriqueCoach.maximum && HistoriqueCoach.lire().last?.question == "q59" && HistoriqueCoach.lire().last?.reponse == r)
        HistoriqueCoach.actif = false; #expect(!FileManager.default.fileExists(atPath: HistoriqueCoach.fichier.path), "effacé quand on y renonce")
    }
    @Test func questionInconnueSansMoteur() async throws {
        let s = SessionCoach(.init()); s.demander("  "); #expect(s.messages.isEmpty)
        s.demander("Raconte-moi une blague"); try await attendre(s)
        #expect(s.messages.last?.reponse?.source == .limite)
        s.demander("C'est quoi une fourchette ?"); try await attendre(s)
        #expect(s.messages.last?.reponse?.source == .glossaire)
    }
}
