import Foundation
import ReglesEchecs
import Testing
@testable import Moteurs

struct ReferenceMaia: Decodable, Sendable {
    var fen: String?
    var coups: String
    var elo: Int, eloAdverse: Int
    var plateau: [Int]
    var probabilites: [String: Double]
    var issue: [Double]
    var partie: Partie {
        get throws {
            Partie(depart: try fen.map { try Position(fen: $0) } ?? .initiale, coupsUCI: coups.split(separator: " ").map(String.init))!
        }
    }
    static let toutes: [ReferenceMaia] = {
        let u = Bundle.module.url(forResource: "maia3-5m", withExtension: "json", subdirectory: "Ressources")!
        return try! JSONDecoder().decode([ReferenceMaia].self, from: Data(contentsOf: u))
    }()
}

struct EncodageMaiaTests {
    @Test(arguments: ReferenceMaia.toutes.indices) func identiqueAuCodeOfficiel(_ i: Int) throws {
        let r = ReferenceMaia.toutes[i], g = try r.partie
        let e = EncodageMaia.encoder(g.positions)
        #expect(e.indices.filter { e[$0] != 0 } == r.plateau)
        #expect(Set(g.position.coupsLegaux().map(\.uci)) == Set(r.probabilites.keys))
    }
    @Test func tirageRespecteLesProbabilites() {
        let a = Coup(uci: "e2e4")!, b = Coup(uci: "d2d4")!, c = Coup(uci: "a2a3")!
        let p = PredictionMaia(candidats: [.init(coup: a, probabilite: 0.7), .init(coup: b, probabilite: 0.29), .init(coup: c, probabilite: 0.01)], gain: 0.5, nulle: 0, perte: 0.5)
        var h = SystemRandomNumberGenerator()
        let n = (0..<4000).map { _ in p.tirer(seuil: 0.05, hasard: &h)! }
        #expect(!n.contains(c))
        #expect(abs(Double(n.count { $0 == a }) / 4000 - 0.7 / 0.99) < 0.05)
        #expect(p.tirer(temperature: 0, hasard: &h) == a)
    }
}

#if canImport(CoreML)
@Suite(.serialized, .enabled(if: dossierReseaux != nil, "KAZECHECS_RESEAUX non défini"))
struct MaiaTests {
    /// Le modèle embarqué est en virgule flottante 16 bits : écart maximal mesuré de 1,01 point de pourcentage.
    @Test func fideleAPyTorch() async throws {
        let m = MoteurMaia(url: dossierReseaux!.appendingPathComponent("Maia3-5M.mlpackage"), unites: .cpuOnly)
        for r in ReferenceMaia.toutes {
            let p = try await m.predire(try r.partie, elo: r.elo, eloAdverse: r.eloAdverse)
            for (u, q) in r.probabilites {
                #expect(abs(p.probabilite(Coup(uci: u)!) - q) < 0.02, "\(u) \(r.coups)")
            }
            #expect(abs(p.gain - r.issue[2]) < 0.01)
        }
    }
    @Test func modeleCompletSeCharge() async throws {
        let m = MoteurMaia(url: dossierReseaux!.appendingPathComponent("Maia3-23M.mlpackage"), modele: .complet, unites: .cpuOnly)
        let p = try await m.predire(Partie(), elo: 1500, eloAdverse: 1500)
        #expect(["e2e4", "d2d4"].contains(p.candidats[0].coup.uci))
        await m.liberer()
        #expect(await !m.estDemarre)
    }
}
#endif
