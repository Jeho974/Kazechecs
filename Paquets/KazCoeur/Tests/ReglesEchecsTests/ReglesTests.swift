import Foundation
import Testing
@testable import ReglesEchecs

struct ReglesTests {
    @Test func fenAllerRetour() throws {
        for (f, _) in PerftTests.cas { #expect(try Position(fen: f).fen == f) }
        #expect(throws: ErreurFEN.nombreDeRois) { try Position(fen: "8/8/8/8/8/8/8/K7 w - - 0 1") }
        #expect(throws: ErreurFEN.placementInvalide) { try Position(fen: "9/8/8/8/8/8/8/K6k w - - 0 1") }
        #expect(throws: ErreurFEN.roiAdverseEnEchec) { try Position(fen: "k7/8/8/8/8/8/8/R6K w - - 0 1") }
        #expect(throws: ErreurFEN.pionMalPlace) { try Position(fen: "k6P/8/8/8/8/8/8/K7 w - - 0 1") }
    }
    @Test func sanFrancaisEtInternational() throws {
        let p = try Position(fen: "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
        for c in p.coupsLegaux() {
            for s in StyleNotation.allCases {
                #expect(Notation.lire(Notation.san(c, dans: p, style: s), dans: p, style: s) == c)
            }
        }
        #expect(Notation.san(Coup(uci: "e5f7")!, dans: p) == "Cxf7")
        #expect(Notation.san(Coup(uci: "e1c1")!, dans: p) == "O-O-O")
        let q = try Position(fen: "7k/P7/8/8/8/8/8/K7 w - - 0 1")
        #expect(Notation.san(Coup(uci: "a7a8q")!, dans: q) == "a8=D+")
        #expect(Notation.lire("a8D", dans: q) == Coup(uci: "a7a8q"))
    }
    @Test func desambiguisation() throws {
        let p = try Position(fen: "4k3/8/8/8/8/2N3N1/8/4K1N1 w - - 0 1")
        #expect(Notation.san(Coup(uci: "c3e2")!, dans: p) == "Cce2")
        #expect(Notation.san(Coup(uci: "g3e2")!, dans: p) == "Cg3e2")
        let q = try Position(fen: "k7/8/8/2Q5/8/8/2Q1Q3/K7 w - - 0 1")
        #expect(Notation.san(Coup(uci: "c2e4")!, dans: q).hasPrefix("Dc2e4") == false)
    }
    @Test func matEtPat() throws {
        #expect(try Position(fen: "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3").estMat)
        #expect(try Position(fen: "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1").estPat)
    }
    @Test func positionsMortes() throws {
        for (f, v) in [("4k3/8/8/p1p1p1p1/P1P1P1P1/8/8/4K3 w - - 0 1", true), ("8/8/4k3/1p1p1p1p/1P1P1P1P/4K3/8/8 b - - 0 1", true),
                       // Un pion libre, un pion à prendre, une prise possible, une pièce de plus : la partie continue.
                       ("4k3/8/8/p1p1p1p1/P1P1P3/6P1/8/4K3 w - - 0 1", false), ("4k3/8/8/p1p5/P1P5/8/8/4K3 w - - 0 1", false), ("4k3/8/8/p1p1p1p1/P1P1PPP1/8/8/4K3 w - - 0 1", false),
                       ("4k3/8/8/p1p1p1p1/P1P1P1P1/8/8/3NK3 w - - 0 1", false), ("4k3/8/8/8/8/8/8/4K3 w - - 0 1", false)] as [(String, Bool)] {
            let p = try Position(fen: f)
            #expect(p.positionBloquee == v && p.miroir.positionBloquee == v, "\(f)")
        }
        #expect(Partie(depart: try Position(fen: "4k3/8/8/p1p1p1p1/P1P1P1P1/8/8/4K3 w - - 0 1")).finAutomatique?.raison == .positionMorte)
    }
    @Test func materielInsuffisant() throws {
        for (f, v) in [("8/8/4k3/8/8/3K4/8/8 w - - 0 1", true), ("8/8/4k3/8/8/3KN3/8/8 w - - 0 1", true),
                       ("8/8/4k3/8/8/3KNN2/8/8 w - - 0 1", false), ("8/2b5/4k3/8/8/3KB3/8/8 w - - 0 1", true),
                       ("8/1b6/4k3/8/8/3KB3/8/8 w - - 0 1", false), ("8/8/4k3/8/8/3KP3/8/8 w - - 0 1", false)] {
            #expect(try Position(fen: f).materielInsuffisant == v, "\(f)")
        }
        #expect(try !Position(fen: "8/8/4k3/8/8/3KN3/8/q7 w - - 0 1").peutMater(.blanc))
        #expect(try Position(fen: "8/8/4k3/8/8/3KN3/8/r7 w - - 0 1").peutMater(.blanc))
    }
    @Test func repetitions() {
        var g = Partie()
        let boucle = ["g1f3", "g8f6", "f3g1", "f6g8"]
        for u in boucle + boucle { let ok = g.jouer(Coup(uci: u)!); #expect(ok) }
        #expect(g.repetitions == 3)
        #expect(g.nulleReclamable == .tripleRepetition)
        #expect(g.finAutomatique == nil)
        for u in boucle + boucle { let ok = g.jouer(Coup(uci: u)!); #expect(ok) }
        #expect(g.finAutomatique?.raison == .quintupleRepetition)
    }
    @Test func repetitionPriseEnPassant() throws {
        // Après 1. e4, la case e3 figure en FEN mais aucune prise n'est possible : même position que sans elle.
        let a = Position.initiale.apres(Coup(uci: "e2e4")!)
        let b = try Position(fen: "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1")
        #expect(a.cle == b.cle)
    }
    @Test func cinquanteEtSoixanteQuinzeCoups() throws {
        var g = Partie(depart: try Position(fen: "8/8/4k3/8/8/3K4/7R/8 w - - 99 80"))
        #expect(g.nulleReclamable == nil)
        g.jouer(Coup(uci: "h2h1")!)
        #expect(g.nulleReclamable == .cinquanteCoups)
        var h = Partie(depart: try Position(fen: "8/8/4k3/8/8/3K4/7R/8 w - - 149 120"))
        h.jouer(Coup(uci: "h2h1")!)
        #expect(h.finAutomatique?.raison == .soixanteQuinzeCoups)
        // Le mat prime sur la règle des 75 coups.
        var m = Partie(depart: try Position(fen: "k7/8/1K6/8/8/8/8/7R w - - 149 120"))
        m.jouer(Coup(uci: "h1h8")!)
        #expect(m.finAutomatique?.raison == .mat)
    }
    @Test func pgnVariantesEtCommentaires() throws {
        let t = """
        [Event "Test \\"guillemets\\""]
        [White "A"]
        [Black "B"]
        [Result "1-0"]

        {Début} 1. e4 e5 (1... c5 {Sicilienne} 2. Nf3 (2. c3 d5) 2... d6) (1... e6) 2. Nf3! $14 Nc6
        ; commentaire de ligne
        3. Bb5 a6?! 1-0
        """
        let a = try LecteurPGN.lire(t)
        #expect(a.entetes["Event"] == "Test \"guillemets\"")
        #expect(a.lignePrincipale.count == 6)
        #expect(a.racine.commentaire == "Début")
        #expect(a[a.ligne()[0]].enfants.count == 3)
        #expect(a[a.ligne()[2]].nags.sorted() == [1, 14])
        #expect(a.resultat == .blancs)
        let b = try LecteurPGN.lire(a.pgn())
        #expect(b.pgn() == a.pgn())
        let c = try LecteurPGN.lire(a.pgn(style: .francaise))
        #expect(c.pgn() == a.pgn())
    }
    @Test func pgnErreurs() {
        #expect(throws: ErreurPGN.vide) { try LecteurPGN.lire("  ") }
        #expect(throws: ErreurPGN.coupIllegal("Nf6", 1)) { try LecteurPGN.lire("1. Nf6") }
        #expect(throws: (any Error).self) { try LecteurPGN.lire("1. e4 (1. d4") }
    }
    @Test func pgnPlusieursEtFEN() throws {
        let t = "[White \"A\"]\n\n1. e4 *\n\n[White \"B\"]\n[FEN \"7k/P7/8/8/8/8/8/K7 w - - 0 1\"]\n\n1. a8=Q+ 1-0\n"
        let l = LecteurPGN.decouper(t)
        #expect(l.count == 2)
        #expect(try LecteurPGN.lire(l[1]).lignePrincipale.first?.promotion == .dame)
    }
    @Test func partieCodable() throws {
        let g = Partie(coupsUCI: ["e2e4", "e7e5", "g1f3"])!
        let d = try JSONEncoder().encode(g)
        #expect(try JSONDecoder().decode(Partie.self, from: d) == g)
    }
    @Test func roquePerduApresPriseDeTour() throws {
        let p = try Position(fen: "r3k2r/8/8/8/8/8/6b1/R3K2R b KQkq - 0 1")
        #expect(p.apres(Coup(uci: "g2h1")!).roques == [.grandBlanc, .petitNoir, .grandNoir])
    }
}
