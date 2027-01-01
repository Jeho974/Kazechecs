import Foundation
import ReglesEchecs
import Testing
@testable import Moteurs

/// Dossier des réseaux, fourni par la CI (`KAZECHECS_RESEAUX`).
let dossierReseaux = ProcessInfo.processInfo.environment["KAZECHECS_RESEAUX"].map { URL(fileURLWithPath: $0) }
let reseauStockfish = dossierReseaux?.appendingPathComponent(MoteurStockfish.nomReseau)

@Suite(.serialized, .enabled(if: dossierReseaux != nil, "KAZECHECS_RESEAUX non défini"))
struct StockfishTests {
    let moteur = MoteurStockfish(reseau: reseauStockfish!)

    @Test func trouveUnMat() async throws {
        let p = try Position(fen: "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1")
        let r = try await moteur.resultat(p, limite: .profondeur(8))
        #expect(r.meilleur == Coup(uci: "d1d8"))
        #expect(r.premiere?.evaluation.mat == 1)
    }
    @Test func multiPVEtHistorique() async throws {
        await moteur.regler(ReglagesMoteur(threads: 2, hachage: 32, multiPV: 3))
        let g = Partie(coupsUCI: ["e2e4", "e7e5", "g1f3"])!
        let r = try await moteur.resultat(g, limite: .noeuds(50_000))
        #expect(r.lignes.map(\.rang) == [1, 2, 3])
        #expect(r.lignes.allSatisfy { g.position.estLegal($0.coups[0]) })
        #expect(r.premiere?.evaluation.gain != nil)
        #expect(abs(r.premiere!.evaluation.centipions) < 150)
    }
    @Test func arretPropreEtEnchainement() async throws {
        for _ in 0..<20 {
            let flux = try await moteur.analyser(Partie(), limite: .infinie)
            var fini = false, lignes = 0
            for await e in flux {
                switch e {
                case .ligne: lignes += 1; if lignes == 3 { await moteur.arreter() }
                case .meilleurCoup(let c): fini = c != nil
                }
            }
            #expect(fini)
        }
    }
    @Test func nouvelleAnalyseRemplaceLaPrecedente() async throws {
        let a = try await moteur.analyser(Partie(), limite: .infinie)
        let b = try await moteur.analyser(Partie(depart: Position(fen: "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1")), limite: .profondeur(6))
        var finA = false, finB = false
        for await e in a { if case .meilleurCoup = e { finA = true } }
        for await e in b { if case .meilleurCoup = e { finB = true } }
        #expect(finA && finB)
    }
    @Test func annulationDeTache() async throws {
        let m = moteur
        let t = Task { try await m.resultat(Partie(), limite: .infinie) }
        try await Task.sleep(for: .milliseconds(200))
        t.cancel()
        await #expect(throws: CancellationError.self) { try await t.value }
        let r = try await m.resultat(Partie(), limite: .profondeur(5))
        #expect(r.meilleur != nil)
    }
    @Test func liberationEtRedemarrage() async throws {
        for _ in 0..<3 {
            _ = try await moteur.analyser(Partie(), limite: .infinie)
            await moteur.liberer()
            #expect(await !moteur.estDemarre)
            #expect(try await moteur.resultat(Partie(), limite: .profondeur(4)).meilleur != nil)
        }
    }
    @Test func positionsTerminalesEtRefusees() async throws {
        let mat = try Position(fen: "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3")
        let r = try await moteur.resultat(mat, limite: .profondeur(5))
        #expect(r.meilleur == nil)
        #expect(r.premiere?.evaluation.mat == 0)
        await #expect(throws: ErreurMoteur.positionRefusee) { try await moteur.resultat(Position(), limite: .profondeur(1)) }
    }
    @Test func reseauAbsent() async {
        let m = MoteurStockfish(reseau: URL(fileURLWithPath: "/inexistant.nnue"))
        await #expect(throws: ErreurMoteur.reseauAbsent("inexistant.nnue")) { try await m.demarrer() }
    }
}

struct EvaluationTests {
    @Test func probabiliteEtTexte() {
        #expect(Evaluation(centipions: 0).probabiliteDeGain == 0.5)
        #expect(Evaluation(centipions: 30000, mat: 2).probabiliteDeGain == 1)
        #expect(Evaluation(centipions: 134).texte == "+1,3")
        #expect(Evaluation(centipions: -30000, mat: -2).texte == "−M2")
        #expect(Evaluation(centipions: -3).texte == "0,0")
        #expect(Evaluation(centipions: 50, gain: 200, nulle: 700, perte: 100).inverse.gain == 100)
    }
}

@Suite struct LignesEnCoursTests {
    private func ligne(_ rang: Int, _ coup: String, _ p: Int = 10, exacte: Bool = true) -> LigneAnalyse {
        LigneAnalyse(rang: rang, profondeur: p, evaluation: Evaluation(centipions: 0), coups: [Coup(uci: coup)!], estExacte: exacte)
    }
    @Test func jamaisDeuxFoisLeMemeCoup() {
        var s = LignesEnCours()
        for (i, c) in ["e2e4", "d2d4", "g1f3"].enumerated() { s.recevoir(ligne(i + 1, c)) }
        // d4 passe premier : e4 prend sa place en attendant le calcul suivant.
        s.recevoir(ligne(1, "d2d4", 11))
        #expect(s.lignes.map { $0.coups[0].uci } == ["d2d4", "e2e4", "g1f3"] && s.lignes.map(\.rang) == [1, 2, 3] && s.lignes.map(\.profondeur) == [11, 10, 10])
        // Une borne ne remplace pas un score exact, mais comble un rang vide.
        #expect(!s.recevoir(ligne(2, "c2c4", 11, exacte: false)) && s.lignes[1].coups[0].uci == "e2e4")
        #expect(s.recevoir(ligne(4, "c2c4", 11, exacte: false)) && s.lignes.count == 4)
    }
}
