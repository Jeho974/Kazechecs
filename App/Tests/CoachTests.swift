import Coach
import Contenus
import Foundation
import Progression
import ReglesEchecs
import Testing
@testable import KazEchecs

/// Profil, erreurs et placement, à partir de vraies données d'analyse.
@Suite(.serialized) @MainActor struct CoachPersonnaliseTests {
    private final class Reperes {}
    /// Huit parties simulées, analysées par Stockfish.
    private func exemples() throws -> [PartieJouee] {
        let u = try #require(Bundle(for: Reperes.self).url(forResource: "exemple", withExtension: "json"))
        return try JSONDecoder().decode([PartieJouee].self, from: Data(contentsOf: u))
    }

    @Test func conseilsExistent() {
        for c in Faiblesse.allCases.map({ Conseil.pour($0) }) + Competence.allCases.map({ Conseil.pour($0) }) {
            #expect(!c.lecons.isEmpty && !c.themes.isEmpty && c.lecon != nil && c.theme != nil)
            for l in c.lecons { #expect(Contenus.lecon(l) != nil, "\(l)") }
            for t in c.themes { #expect(ThemesPuzzles.noms[t] != nil, "\(t)") }
        }
    }
    @Test func profilDepuisDesParties() async throws {
        let l = try exemples(), t = ContinuousClock.now
        let r = await SuiviJoueur.calculer(l, puzzles: [], finales: [], elo: 1200, cache: [:])
        print("MESURE profil : \(l.count) parties en \(ContinuousClock.now - t)")
        #expect(r.cache.count == 8 && r.competences.count == 17)
        let s = Dictionary(uniqueKeysWithValues: r.competences.map { ($0.competence, $0) })
        // Huit parties : la précision est connue ; sans puzzle, la tactique ne l'est pas.
        #expect(s[.precision]?.score != nil && s[.precision]?.parties == 8 && s[.tactique]?.score == nil && s[.attaque]?.score == nil)
        #expect(s[.temps]?.parties == 8)
        #expect(r.habitudes.contains { $0.faiblesse == .pieceEnPrise && $0.estRecurrente && $0.surParties == 8 })
        // Le cache rend exactement le même résultat.
        let r2 = await SuiviJoueur.calculer(l, puzzles: [], finales: [], elo: 1200, cache: r.cache)
        #expect(r2.competences == r.competences && r2.habitudes == r.habitudes)
        // Chaque faute est rejouable et garde le lien vers sa partie.
        for f in r.cache.values.flatMap(\.fautes) {
            #expect(f.position.estLegal(f.solution[0]) && f.joue != nil && f.analyse != nil && l.contains { $0.id == f.partie } && !f.exercices.isEmpty)
        }
    }
    @Test func rythmeRelu() throws {
        var p = try #require(try exemples().first)
        #expect(p.rythme?.depart == 600 && p.rythme?.restants.count == p.temps?.count)
        p.temps = nil; #expect(p.rythme == nil)
        p.temps = [1, 2]; #expect(p.rythme == nil, "durées incomplètes")
    }
    @Test func plusieursBonnesReponses() async throws {
        let m = Magasin.commun, id = "erreur-essai-0"
        let c = Revision(id: id, sujet: .erreur(fen: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2", solution: ["g1f3"], theme: nil, partie: "essai"), suivi: CarteRevision(echeance: .now.addingTimeInterval(-60)))
        m.enregistrer(c); defer { m.supprimer(m.cartes[id] ?? c) }
        func attendre(_ s: SessionErreurs) async throws { for _ in 0..<600 where s.etat == .verification { try await Task.sleep(for: .milliseconds(50)) } }
        // Un autre bon coup que celui de la solution est accepté.
        let s = SessionErreurs(.init(une: id)); await s.demarrer()
        #expect(s.etat == .resolution && s.exercice == .meilleurCoup)
        s.jouer(Coup(uci: "b1c3")!); try await attendre(s)
        #expect(s.etat == .reussi && s.reussis == 1 && m.cartes[id]?.suivi.succes == 1, "\(s.message ?? "")")
        // Une faute est refusée, la position est rendue et la révision rapprochée.
        let k = SessionErreurs(.init(une: id)); await k.demarrer()
        k.jouer(Coup(uci: "e1e2")!); try await attendre(k)
        #expect(k.etat == .resolution && k.rates == 1 && k.position.trait == .blanc && m.cartes[id]?.suivi.oublis == 1, "\(k.message ?? "")")
        k.jouer(Coup(uci: "g1f3")!)
        #expect(k.etat == .reussi && k.reussis == 0, "retrouvé après une faute : pas compté comme réussi")
    }
    @Test func placementEnregistre() throws {
        func p(_ n: Double) -> PlacementFait { .init(date: .now, niveau: n, ecart: 150, confiance: 0.7, reponses: 12, domaines: ["tactique": [2, 3]]) }
        #expect([350, 500, 900, 1400, 1950, 2500].map { p($0).parcours.rawValue } == [1, 1, 2, 4, 6, 6])
        var d = Profil.Donnees(); d.placement = p(1234); d.objectif = .tournois
        #expect(try JSONDecoder().decode(Profil.Donnees.self, from: JSONEncoder().encode(d)) == d)
        // Un champ abîmé n'emporte pas les autres.
        let a = try JSONDecoder().decode(Profil.Donnees.self, from: Data(#"{"niveauOuvert":4,"objectif":"inconnu","placement":{"date":1}}"#.utf8))
        #expect(a.niveauOuvert == 4 && a.objectif == nil && a.placement == nil)
    }
}
