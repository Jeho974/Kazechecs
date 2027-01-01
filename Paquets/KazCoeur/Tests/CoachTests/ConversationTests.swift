import Foundation
import Moteurs
import ReglesEchecs
import Testing
@testable import Coach

@Suite struct ConversationTests {
    func p(_ f: String) throws -> Position { try Position(fen: f) }
    func ligne(_ rang: Int, _ cp: Int, _ coups: String, mat: Int? = nil) -> LigneAnalyse { .init(rang: rang, profondeur: 18, evaluation: .init(centipions: cp, mat: mat), coups: coups.split(separator: " ").compactMap { Coup(uci: String($0)) }) }
    func demander(_ q: String, _ x: ContexteConversation, _ f: FaitsMoteur = .init()) -> ReponseConversation { Conversation.repondre(Comprehension.lire(q, dans: x.position, termes: Array(x.glossaire.keys)), x, faits: f) }

    @Test(arguments: [
        ("Pourquoi ce coup est-il mauvais ?", Intention.mauvais), ("Pourquoi ne puis-je pas prendre cette pièce ?", .prendre), ("Quelle est la menace adverse ?", .menace),
        ("Que dois-je jouer ?", .jouer), ("Comment protéger mon roi ?", .roi), ("Comment gagner cette finale ?", .finale), ("Quel est mon meilleur plan ?", .plan),
        ("Pourquoi Stockfish recommande ce coup ?", .recommande), ("Quels sont mes défauts ?", .defauts), ("Quelle ouverture correspond à mon style ?", .ouverture),
        ("Que dois-je travailler aujourd'hui ?", .travailler), ("QUI EST MIEUX ???", .evaluation), ("et si je joue Cf3 ?", .coup), ("Que vaut e4 ?", .coup), ("Nf3?", .coup),
        ("Suis-je en danger", .menace), ("c'est quoi un pion passé protégé ?", .definition), ("Qu'est-ce qu'une fourchette", .definition), ("Raconte-moi une blague", .inconnue), ("", .inconnue),
    ]) func comprend(_ q: String, _ i: Intention) {
        #expect(Comprehension.lire(q, dans: .initiale, termes: ["Pion passé", "Pion passé protégé", "Fourchette", "Fou"]).intention == i, "\(q)")
    }
    @Test func detailsDeLaQuestion() throws {
        #expect(Comprehension.lire("c'est quoi un pion passé protégé ?", dans: .initiale, termes: ["Pion passé", "Pion passé protégé"]).terme == "Pion passé protégé")
        #expect(Comprehension.lire("Et si je joue « Cf3 » ?", dans: .initiale).coup == Coup(uci: "g1f3"))
        let d = Comprehension.lire("Puis-je manger le cavalier en e5 ?", dans: .initiale)
        #expect(d.piece == .cavalier && d.cases.map(\.nom) == ["e5"])
        // Un coup illégal n'est jamais retenu.
        #expect(Comprehension.lire("Et Dh5 ?", dans: .initiale).coup == nil)
    }
    /// Toutes les suggestions proposées sont comprises.
    @Test func suggestionsComprises() throws {
        for f in ["rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "8/5k2/8/8/3K4/3P4/8/8 w - - 0 1"] {
            let x = ContexteConversation(position: try p(f))
            for q in Conversation.suggestions(x) { #expect(Comprehension.lire(q, dans: x.position).intention != .inconnue, "\(q)") }
        }
    }
    @Test func prisesExpliquees() throws {
        // Cavalier cloué : la capture est impossible.
        var x = ContexteConversation(position: try p("4r1k1/8/8/3p4/8/4N3/8/4K3 w - - 0 1"))
        #expect(demander("Pourquoi ne pas prendre en d5 ?", x).texte.contains("Le cavalier en e3 est cloué"))
        // Aucun attaquant, mauvais camp, pièce non précisée.
        x = .init(position: try p("6k1/8/8/3p4/8/8/8/N3K3 w - - 0 1")); #expect(demander("Puis-je prendre le pion ?", x).texte == "Aucune de tes pièces n'attaque le pion en d5.")
        x.camp = .noir; #expect(demander("Puis-je prendre le cavalier ?", x).texte.contains("Ce n'est pas à toi de jouer"))
        x = .init(position: .initiale); #expect(demander("Pourquoi ne puis-je pas prendre cette pièce ?", x).source == .limite)
        // Pion défendu : la dame se perd.
        x = .init(position: try p("6k1/8/4p3/3p4/8/8/3Q4/4K3 w - - 0 1"))
        let c = Coup(uci: "d2d5")!
        #expect(Conversation.besoin(Comprehension.lire("Puis-je prendre en d5 ?", dans: x.position), x) == .lignesEt(c))
        let r = demander("Puis-je prendre en d5 ?", x, .init(lignes: [ligne(1, 600, "e1e2 g8f7")], apres: ligne(1, 150, "e6d5 e1e2")))
        #expect(r.texte.contains("il est défendu et l'échange te coûte du matériel") && r.texte.contains("gaffe") && r.variante.map(\.uci) == ["d2d5", "e6d5", "e1e2"], "\(r.texte)")
        // Roi en échec : la prise attendra.
        x = .init(position: try p("4r1k1/8/8/3p4/8/2N5/8/4K3 w - - 0 1")); #expect(demander("Puis-je prendre en d5 ?", x).texte.contains("Ton roi est en échec"))
    }
    @Test func sansMoteurRienNEstInvente() throws {
        let x = ContexteConversation(position: .initiale)
        for q in ["Que dois-je jouer ?", "Quel est mon plan ?", "Qui est mieux ?", "Que vaut e4 ?"] { let r = demander(q, x); #expect(r.source == .limite && r.variante.isEmpty, "\(q)") }
        // Une ligne illégale est écartée au lieu d'être citée.
        #expect(demander("Que dois-je jouer ?", x, .init(lignes: [ligne(1, 30, "e2e5")])).source == .limite)
        #expect(demander("Quels sont mes défauts ?", x).source == .limite); #expect(demander("Quelle ouverture me convient ?", x).source == .limite)
    }
    @Test func meilleurCoupEtVoisins() throws {
        let x = ContexteConversation(position: .initiale), r = demander("Que dois-je jouer ?", x, .init(lignes: [ligne(1, 30, "e2e4 e7e5 g1f3"), ligne(2, 28, "d2d4 d7d5"), ligne(3, -200, "g2g4 d7d5")]))
        #expect(r.texte.hasPrefix("Le meilleur coup est e4.") && r.source == .stockfish(profondeur: 18) && r.fleches == [Coup(uci: "e2e4")!])
        #expect(r.detail?.contains("Presque aussi bon : d4.") == true, "\(r.detail ?? "")"); #expect(r.detail?.contains("g4") == false)
        // Presque égaux : le coup qu'on sait expliquer passe devant, sans être appelé « le meilleur ».
        let d = ContexteConversation(position: try p("8/P7/8/8/8/2k5/8/K7 w - - 0 1")), v0 = demander("Que dois-je jouer ?", d, .init(lignes: [ligne(1, 620, "a1b1 c3d4"), ligne(2, 615, "a7a8q c3c4")]))
        #expect(v0.texte == "L'un des meilleurs coups est a8=D, qui transforme le pion en dame.", "\(v0.texte)")
        let manque = ContexteConversation(position: try p("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1"))
        #expect(demander("Que vaut g3 ?", manque, .init(lignes: [ligne(1, 30000, "d1d8", mat: 1)], apres: ligne(1, -700, "g8f8"))).texte == "g3 laisse passer un mat : Td8#.")
        var garde = r; garde.suites = []
        #expect(try JSONDecoder().decode(ReponseConversation.self, from: JSONEncoder().encode(garde)) == garde)
        var abimee = garde; abimee.variante = [Coup(uci: "a1a8")!]
        #expect(try JSONDecoder().decode(ReponseConversation.self, from: JSONEncoder().encode(abimee)).variante.isEmpty, "coup illégal écarté")
        #expect(r.actions == [.reviser(Coup(uci: "e2e4")!)])
        let v = demander("Que vaut e4 ?", x, .init(lignes: [ligne(1, 30, "e2e4 e7e5")], apres: ligne(1, -30, "e7e5"))); #expect(v.texte.hasPrefix("e4 est le meilleur coup."))
    }
    @Test func finDePartie() throws {
        let mat = ContexteConversation(position: try p("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3"))
        #expect(demander("Que dois-je jouer ?", mat).texte == "La partie est finie : les Blancs sont mats."); #expect(Conversation.besoin(.init(.jouer), mat) == .rien)
        let pat = ContexteConversation(position: try p("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")); #expect(demander("Qui est mieux ?", pat).texte.contains("pat"))
        // Donner mat ne demande aucun moteur.
        let m = ContexteConversation(position: try p("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1")); #expect(demander("Et Ta8 ?", m).texte.contains("donne mat"))
    }
    @Test func menacesEtRoi() throws {
        var x = ContexteConversation(position: try p("r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3"))
        #expect(demander("Quelle est la menace adverse ?", x).texte.contains("mat en un coup : Dxf7#"))
        x = .init(position: .initiale); #expect(demander("Quelle est la menace adverse ?", x).texte.hasPrefix("Aucune menace immédiate"))
        x = .init(position: try p("r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4"))
        #expect(demander("Comment protéger mon roi ?", x, .init(lignes: [ligne(1, 30, "e1g1 g8f6")])).texte.contains("Stockfish l'approuve"))
        #expect(demander("Comment protéger mon roi ?", x, .init(lignes: [ligne(1, 30, "c2c3 g8f6")])).texte.contains("Stockfish regarde d'abord c3"))
    }
    @Test func progression() {
        let h = Habitude(faiblesse: .pieceEnPrise, fois: 6, parties: 5, surParties: 8, cout: 90, derniere: .now)
        let x = ContexteConversation(position: .initiale, profil: .init(habitudes: [h], seance: ["Trois puzzles", "Une leçon"], ouvertures: [.init(nom: "Italienne", parties: 4, taux: 0.75), .init(nom: "Sicilienne", parties: 2, taux: 1)], conseillees: ["Italienne"]))
        #expect(demander("Quels sont mes défauts ?", x).texte.contains("dans 5 parties sur 8"))
        #expect(demander("Que dois-je travailler aujourd'hui ?", x).texte.hasPrefix("Ta séance du jour : trois puzzles et une leçon."))
        // Deux parties ne suffisent pas pour conclure.
        #expect(demander("Quelle ouverture me convient ?", x).texte.contains("Italienne, avec 75 %"))
    }
    @Test func reformulationFidele() {
        let o = "Cf3 est une gaffe : environ 24 % de chances de gagner en moins. L'adversaire répond Dxf3."
        #expect(Fidelite.respecte("Cf3 te coûte environ 24 % de chances : après Dxf3, tu perds une pièce.", original: o))
        #expect(!Fidelite.respecte("Cf3 perd 40 % de chances.", original: o)); #expect(!Fidelite.respecte("Joue plutôt Cc3.", original: o)); #expect(!Fidelite.respecte("  ", original: o))
        #expect(!Fidelite.respecte(String(repeating: "mot ", count: 100), original: o))
    }
}
