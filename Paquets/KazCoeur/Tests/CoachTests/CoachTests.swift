import Foundation
import Moteurs
import ReglesEchecs
import Testing
@testable import Coach

private func pos(_ f: String) -> Position { try! Position(fen: f, verifier: false) }
private func c(_ u: String) -> Coup { Coup(uci: u)! }

struct EchangesTests {
    @Test(arguments: [
        ("4k3/8/8/3p4/8/8/8/3RK3 w - - 0 1", "d1d5", 100), ("4k3/8/4p3/3p4/8/8/8/3RK3 w - - 0 1", "d1d5", -400),
        ("4k3/8/2n5/4p3/8/5N2/8/4K3 w - - 0 1", "f3e5", -220), ("4k3/8/2n5/4p3/8/5N2/7B/4K3 w - - 0 1", "f3e5", 100),
        ("3rk3/3r4/8/8/8/8/3R4/3RK3 w - - 0 1", "d2d7", 0), ("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6", 100),
        ("4k3/8/8/8/3q4/4P3/8/4K3 w - - 0 1", "e3d4", 950), ("2r1k3/8/8/8/8/8/2Q5/2R1K3 w - - 0 1", "c2c8", 500),
    ]) func bilan(_ f: String, _ u: String, _ v: Int) { #expect(Echanges.gain(c(u), dans: pos(f)) == v) }
    @Test func piecesEnPrise() {
        let p = pos("4k3/8/8/3n4/8/8/8/3RK3 b - - 0 1")
        #expect(Echanges.enPrise(.noir, dans: p).map(\.case.nom) == ["d5"])
        #expect(Echanges.enPrise(.noir, dans: pos("4k3/8/4p3/3n4/8/8/8/3RK3 b - - 0 1")).isEmpty)
    }
}

struct MotifsTests {
    @Test func fourchetteDeCavalier() {
        let m = Detecteurs.apres(c("d5c7"), dans: pos("r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1"))
        guard case .fourchette(let a, let cibles)? = m.first else { Issue.record("\(m)"); return }
        #expect(a.nom == "c7" && cibles.map(\.nom) == ["e8", "a8"])
    }
    @Test func fausseFourchetteSiLaPieceEstPrise() {
        #expect(Detecteurs.apres(c("d5c7"), dans: pos("r3k3/8/1b6/3N4/8/8/8/4K3 w - - 0 1")).allSatisfy { $0.theme != "fourchette" })
    }
    @Test func clouages() {
        let m = Detecteurs.apres(c("f1b5"), dans: pos("4k3/8/2n5/8/8/8/8/4KB2 w - - 0 1"))
        #expect(m.contains(.clouage(clouee: Case("c6")!, par: Case("b5")!, derriere: Case("e8")!, absolu: true)))
        let r = Detecteurs.apres(c("c1g5"), dans: pos("3qk3/8/5n2/8/8/8/8/2B1K3 w - - 0 1"))
        #expect(r.contains(.clouage(clouee: Case("f6")!, par: Case("g5")!, derriere: Case("d8")!, absolu: false)))
    }
    @Test func enfilade() {
        let m = Detecteurs.apres(c("a1a8"), dans: pos("8/8/8/8/8/8/6K1/R7 w - - 0 1"))
        #expect(m.isEmpty)
        let n = Detecteurs.apres(c("b1b8"), dans: pos("8/8/8/8/8/8/k5K1/1R6 w - - 0 1"))
        #expect(n.isEmpty)
        let e = Detecteurs.apres(c("a1a8"), dans: pos("8/8/8/8/8/8/6K1/R7 w - - 0 1").avec(["d8": Piece(.roi, .noir), "h8": Piece(.dame, .noir)]))
        #expect(e.contains(.enfilade(devant: Case("d8")!, derriere: Case("h8")!, par: Case("a8")!)))
    }
    @Test func matDuCouloirEtDecouverte() {
        #expect(Detecteurs.apres(c("d1d8"), dans: pos("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")) == [.matDuCouloir])
        let m = Detecteurs.apres(c("e4c5"), dans: pos("4q1k1/8/8/8/4N3/8/8/4R1K1 w - - 0 1"))
        #expect(m.contains { $0.theme == "decouverte" })
    }
    @Test func pionsPasses() {
        #expect(Detecteurs.pionsPasses(.blanc, dans: pos("4k3/p7/8/3P4/8/8/P7/4K3 w - - 0 1")).map(\.nom) == ["d5"])
    }
}

extension Position {
    func avec(_ l: [String: Piece]) -> Position { var p = self; for (k, v) in l { p[Case(k)!] = v }; return p }
}

struct ClassementTests {
    @Test func seuils() {
        let e = Evaluation(centipions: 0)
        func q(_ p: Double) -> QualiteCoup { Classement.qualite(perte: p, estMeilleur: false, avant: e) }
        #expect([0.1, 1, 3, 7, 12, 30].map(q) == [.excellent, .excellent, .bon, .imprecision, .erreur, .gaffe])
    }
    @Test func perdreUnPionNeCompteGuereQuandToutEstGagne() {
        let grave = Classement.perte(avant: .init(centipions: 0), apres: .init(centipions: -300))
        let benin = Classement.perte(avant: .init(centipions: 1300), apres: .init(centipions: 1000))
        #expect(grave > 20 && benin < 3)
    }
    @Test func precision() {
        #expect(Precision.coup(perte: 0) == 100)
        #expect(Precision.coup(perte: 30) < 30)
        let parfaite = Precision.partie(gains: Array(repeating: 50, count: 41), couleur: .blanc)!
        #expect(parfaite > 99.9)
        #expect(Precision.partie(gains: [50], couleur: .blanc) == nil)
    }
}

let reseaux = ProcessInfo.processInfo.environment["KAZECHECS_RESEAUX"].map { URL(fileURLWithPath: $0) }

@Suite(.serialized, .enabled(if: reseaux != nil, "KAZECHECS_RESEAUX non défini"))
struct AnalysteTests {
    let sf = MoteurStockfish(reseau: reseaux!.appendingPathComponent(MoteurStockfish.nomReseau))

    @Test func matDuBerger() async throws {
        let g = Partie(coupsUCI: ["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"])!
        let b = try await Analyste(moteur: sf).analyser(g, limite: .noeuds(60_000))
        #expect(b.coups.count == 7 && b.evaluations.count == 8)
        #expect(b.coups[5].qualite == .gaffe)
        #expect(b.coups[5].explication?.permet == "Dxf7# donne mat.")
        #expect(b.coups[6].qualite == .meilleur && b.coups[6].perte == 0)
        #expect(b.precisionBlancs! > b.precisionNoirs!)
        #expect(b.momentsCles().contains { $0.indice == 5 })
        #expect(b.evaluations.last!.probabiliteDeGain == 1)
    }
    /// Chaque cas : position, faute, début attendu de l'explication.
    @Test(arguments: [
        ("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 0 3", "f3e5", "Cxe5 gagne le cavalier en e5, non défendu"),
        ("6k1/5ppp/8/8/8/8/r4PPP/1R4K1 b - - 0 1", "a2a3", "Tb8# donne mat sur la dernière rangée"),
        ("r3k3/pp6/2p5/3N4/8/8/PP3PPP/4K3 b - - 0 1", "a7a6", "Cc7+ crée une fourchette"),
    ]) func explications(_ f: String, _ u: String, _ debut: String) async throws {
        var g = Partie(depart: pos(f)); g.jouer(c(u))
        let a = try await Analyste(moteur: sf).analyser(g, limite: .noeuds(100_000)).coups[0]
        #expect(a.qualite.estFaute)
        #expect(a.explication?.permet?.hasPrefix(debut) == true, "\(a.explication?.permet ?? "aucune")")
    }
}

struct MenacesTests {
    @Test func matEtPiecesEnPrise() throws {
        // Mat du berger en vue : Dxf7 est la première menace, quel que soit le trait.
        let p = pos("r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3")
        let m = try #require(Menace.contre(.noir, dans: p))
        #expect(m.first?.nature == .mat && m.first?.coup.uci == "h5f7")
        #expect(Menace.contre(.noir, dans: pos("4k3/8/8/3n4/8/8/8/3RK3 b - - 0 1"))?.map(\.coup.uci) == ["d1d5"])
        #expect(Menace.contre(.noir, dans: pos("4k3/8/4p3/3n4/8/8/8/3RK3 b - - 0 1")) == [])
        #expect(Menace.contre(.noir, dans: pos("4k3/8/8/8/8/8/8/3KR3 b - - 0 1")) == nil, "roi en échec")
        for t in m { #expect(!t.texte.isEmpty) }
    }
}
