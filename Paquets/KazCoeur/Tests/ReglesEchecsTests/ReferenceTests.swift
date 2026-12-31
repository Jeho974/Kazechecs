import Foundation
import Testing
@testable import ReglesEchecs

/// Mêmes réponses que python-chess, écrit indépendamment, sur des positions tirées au hasard (`Scripts/reference-regles.py`).
struct ReferenceTests {
    struct Reference: Decodable {
        struct Cas: Decodable { var fen, coups, san: String; var echec, mat, pat, materiel: Bool; var perft: Int }
        struct Deroulement: Decodable { var coups, fen, resultat: String; var cinquante, triple: Bool }
        var positions: [Cas]
        var parties: [Deroulement]
    }
    static let r = try! JSONDecoder().decode(Reference.self, from: Data(contentsOf: Bundle.module.url(forResource: "reference", withExtension: "json", subdirectory: "Ressources")!))

    @Test func positions() throws {
        #expect(Self.r.positions.count == 900)
        for x in Self.r.positions {
            let p = try Position(fen: x.fen), l = p.coupsLegaux().sorted { $0.uci < $1.uci }
            #expect(l.map(\.uci).joined(separator: " ") == x.coups, "\(x.fen)")
            #expect(l.map { Notation.san($0, dans: p, style: .internationale) }.joined(separator: " ") == x.san, "\(x.fen)")
            #expect(p.echec == x.echec && p.estMat == x.mat && p.estPat == x.pat && p.materielInsuffisant == x.materiel, "\(x.fen)")
            #expect(p.perft(l.count < 20 ? 3 : 2) == x.perft, "\(x.fen)")
            for c in l { for s in StyleNotation.allCases { #expect(Notation.lire(Notation.san(c, dans: p, style: s), dans: p, style: s) == c, "\(x.fen) \(c.uci)") } }
        }
    }
    @Test func parties() throws {
        for x in Self.r.parties {
            let g = try #require(Partie(coupsUCI: x.coups.split(separator: " ").map(String.init)))
            #expect(g.position.cle == (try Position(fen: x.fen)).cle)
            #expect((g.finAutomatique?.resultat ?? .enCours).rawValue == x.resultat, "\(x.fen)")
            #expect((g.position.demiCoups >= 100) == x.cinquante && (g.repetitions >= 3) == x.triple)
        }
    }
}
