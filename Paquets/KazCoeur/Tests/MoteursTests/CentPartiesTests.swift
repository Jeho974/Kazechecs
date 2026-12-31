import Foundation
import ReglesEchecs
import Testing
@testable import Moteurs

/// Cent parties entières entre adversaires de l'app : aucun coup illégal, aucun blocage.
struct CentPartiesTests {
    /// Quatre séries indépendantes de 25 parties, chacune avec ses propres moteurs.
    @Test(.enabled(if: dossierReseaux != nil), arguments: 0..<4) func centPartiesAutomatiques(serie: Int) async throws {
        let sf = MoteurStockfish(reseau: reseauStockfish!)
        #if canImport(CoreML)
        let maia: any PredicteurHumain = MoteurMaia(url: dossierReseaux!.appending(path: "Maia3-5M.mlpackage"))
        let adversaires = Adversaire.tous + [.stockfish(1), .stockfish(3)]
        #else
        let maia: any PredicteurHumain = SansReseau()
        let adversaires = (1...4).map { Adversaire.stockfish($0) }
        #endif
        var fins: [String: Int] = [:], demiCoups = 0
        for n in serie * 25..<(serie + 1) * 25 {
            let a = adversaires[n % adversaires.count], b = adversaires[(n / adversaires.count * 3 + n + 1) % adversaires.count]
            var g = Partie()
            while g.finAutomatique == nil, g.nulleReclamable == nil, g.coups.count < 160 {
                let joueur = g.position.trait == .blanc ? a : b, autre = g.position.trait == .blanc ? b : a
                // Pendule presque vide : les moteurs doivent répondre en quelques millisecondes.
                let d = try await Joueur(humain: maia, stockfish: sf).decider(joueur, g, eloJoueur: autre.niveau, restant: .milliseconds(300))
                let legal = g.jouer(d.coup)
                try #require(legal, "\(joueur.nom) : \(d.coup) dans \(g.position.fen)")
            }
            demiCoups += g.coups.count
            fins[g.finAutomatique?.raison.rawValue ?? g.nulleReclamable?.rawValue ?? "160 demi-coups", default: 0] += 1
        }
        print("série \(serie) : 25 parties, \(demiCoups) demi-coups, fins : \(fins.sorted { $0.value > $1.value })")
        #expect(fins["mat", default: 0] >= 1)
    }
}
#if !canImport(CoreML)
private struct SansReseau: PredicteurHumain {
    func predire(_ partie: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia { throw ErreurMoteur.reseauAbsent("Maia") }
}
#endif
