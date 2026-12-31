import ReglesEchecs
import Testing
@testable import KazEchecs

struct SuiviPiecesTests {
    @Test func deplacementGardeLIdentite() {
        var s = SuiviPieces(.initiale)
        let avant = s.pieces.first { $0.place == Case("e2") }!.id
        s.mettreAJour(Position.initiale.apres(Coup(uci: "e2e4")!))
        #expect(s.pieces.first { $0.place == Case("e4") }?.id == avant)
        #expect(s.pieces.count == 32)
    }
    @Test func roquePriseEtPromotion() throws {
        let p = try Position(fen: "1n2k3/P7/8/8/8/8/8/4K2R w K - 0 1")
        var s = SuiviPieces(p)
        let roi = s.pieces.first { $0.place == Case("e1") }!.id, tour = s.pieces.first { $0.place == Case("h1") }!.id
        s.mettreAJour(p.apres(Coup(uci: "e1g1")!))
        #expect(s.pieces.first { $0.place == Case("g1") }?.id == roi)
        #expect(s.pieces.first { $0.place == Case("f1") }?.id == tour)
        s = SuiviPieces(p)
        let pion = s.pieces.first { $0.place == Case("a7") }!.id
        s.mettreAJour(p.apres(Coup(uci: "a7b8q")!))
        #expect(s.pieces.first { $0.place == Case("b8") }?.id == pion)
        #expect(s.pieces.count == 4)
        s.mettreAJour(p)
        #expect(s.pieces.count == 5)
    }
}
