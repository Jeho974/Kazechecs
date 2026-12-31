import Foundation
import Testing
@testable import ReglesEchecs

struct ImportTests {
    private func identite(_ t: String) throws -> IdentitePartie {
        let a = try LecteurPGN.lire(t, variantes: false)
        return IdentitePartie(entetes: a.entetes, blancs: a.entetes["White"] ?? "", noirs: a.entetes["Black"] ?? "", coups: a.lignePrincipale.map(\.uci).joined(separator: " "), fen: nil, jour: a.entetes["Date"] ?? "")
    }
    private func pgn(_ e: String = "", _ coups: String = "1. e4 e5 2. Nf3 *") -> String { "[White \"Ana\"]\n[Black \"Bob\"]\n[Date \"2026.12.01\"]\n\(e)\n\n\(coups)\n" }

    private func nouvelle(_ d: inout Doublons, _ t: String) throws -> Bool { d.nouvelle(try identite(t)) }

    @Test func doublonsDansUnFichier() throws {
        var d = Doublons()
        let r1 = try nouvelle(&d, pgn())
        #expect(r1 == true)
        let r2 = try nouvelle(&d, pgn())
        #expect(r2 == false, "copie exacte")
        let r3 = try nouvelle(&d, pgn("[Round \"2\"]"))
        #expect(r3 == true, "même coups, autre ronde")
        let r4 = try nouvelle(&d, pgn("[UTCTime \"10:00:00\"]"))
        #expect(r4 == true, "même coups, autre heure")
        let r5 = try nouvelle(&d, pgn("", "1. e4 c5 *"))
        #expect(r5 == true)
    }
    @Test func identifiantsOfficiels() throws {
        var d = Doublons()
        let r6 = try nouvelle(&d, pgn("[Site \"https://lichess.org/AbCdEf12\"]"))
        #expect(r6 == true)
        let r7 = try nouvelle(&d, pgn("[Site \"https://lichess.org/AbCdEf12/black\"]", "1. e4 *"))
        #expect(r7 == false, "même adresse")
        let r8 = try nouvelle(&d, pgn("[Site \"https://lichess.org/AbCdEf13\"]"))
        #expect(r8 == true, "deux adresses : deux parties")
        let r9 = try nouvelle(&d, pgn())
        #expect(r9 == false, "copie sans adresse")
        for (u, v) in [("https://lichess.org/AbCdEf12GhIj", "https://lichess.org/AbCdEf12"), ("https://www.chess.com/game/live/123456", "https://www.chess.com/game/live/123456"),
                       ("https://www.chess.com/analysis/game/live/77?tab=x", "https://www.chess.com/game/live/77"), ("https://lichess.org/study/abc/def", "https://lichess.org/study/abc/def"),
                       ("https://lichess.org", nil), ("https://lichess.org/analysis", nil), ("Chess.com", nil), ("Paris FRA", nil), ("https://example.com/AbCdEf12", nil)] as [(String, String?)] {
            #expect(IdentitePartie.adresse(u) == v, "\(u)")
        }
    }
    @Test func partiesDeLaVersionUn() throws {
        var d = Doublons()
        d.connaitre(try identite(pgn()), ancienne: true)
        #expect(try d.contient(identite(pgn("[Round \"3\"]"))), "la 1.0.0 ne gardait pas la ronde")
        var e = Doublons()
        e.connaitre(try identite(pgn("[Site \"https://lichess.org/AbCdEf12\"]")), ancienne: true)
        #expect(try e.contient(identite(pgn())) && !e.contient(identite(pgn("[Site \"https://lichess.org/ZZZZZZ12\"]"))))
    }
    @Test func varianteFautive() throws {
        let t = pgn("", "1. e4 (1. d4 Zz9 {a ) b} (1. c4 e5)) 1... e5 {ok} 2. Nf3 ; fin ) de ligne\n 2... Nc6 1-0")
        #expect(throws: (any Error).self) { try LecteurPGN.lire(t) }
        let a = try LecteurPGN.lire(t, variantes: false)
        #expect(a.lignePrincipale.count == 4 && a.resultat == .blancs)
        #expect(throws: ErreurPGN.variantesMalFermees) { try LecteurPGN.lire("1. e4 (1. d4 d5", variantes: false) }
    }
    @Test func encodagesEtNotations() throws {
        let t = "[White \"Zoé Müller\"]\r\n\r\n1. e4 e5 2. Cf3 Cc6 3. Fb5 a6 4. O-O *\r\n"
        #expect(try LecteurPGN.lire(LecteurPGN.texte(t.data(using: .windowsCP1252)!)).entetes["White"] == "Zoé Müller")
        #expect(try LecteurPGN.lire(LecteurPGN.texte(Data([0xFF, 0xFE]) + t.data(using: .utf16LittleEndian)!)).entetes["White"] == "Zoé Müller")
        #expect(LecteurPGN.decouper("\u{FEFF}" + t.replacingOccurrences(of: "\r\n", with: "\r") + t).count == 2)
        #expect(try LecteurPGN.lire("1. e4 e5 2. ♘f3 ♞c6 3. ♗b5 *").lignePrincipale.count == 5)
        let p = "[FEN \"3r3k/2P5/8/8/8/8/8/K7 w - - 0 1\"]\n\n"
        for (c, t) in [("cxd8=N", TypePiece.cavalier), ("cxd8=C", .cavalier), ("c8=D", .dame), ("cxd8R", .tour)] {
            #expect(try LecteurPGN.lire(p + "1. \(c) *").lignePrincipale.first?.promotion == t, "\(c)")
        }
    }
    @Test func grosFichier() throws {
        let une = pgn("", "1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6 8. c3 O-O 1-0")
        let l = LecteurPGN.decouper(String(repeating: une + "\n", count: 3000))
        #expect(l.count == 3000)
        #expect(try LecteurPGN.lire(l[2999], variantes: false).lignePrincipale.count == 16)
    }
}
