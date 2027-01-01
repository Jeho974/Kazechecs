import Foundation
import ReglesEchecs
import Testing
@testable import Contenus

/// Validité structurelle : le contrôle par Stockfish est fait par `Scripts/contenus/verifier.py`.
struct ContenusTests {
    @Test func volumes() {
        #expect(Contenus.lecons.count >= 60)
        #expect(Contenus.celebres.count >= 20)
        #expect(Contenus.glossaire.count >= 150)
        for n in NiveauParcours.allCases { #expect(Contenus.lecons(n).count >= 10) }
        #expect(Set(Contenus.lecons.map(\.id)).count == Contenus.lecons.count)
    }
    @Test(arguments: Contenus.lecons) func leconComplete(_ l: Lecon) throws {
        #expect(!l.objectif.isEmpty && l.explication.count >= 2 && !l.erreurFrequente.isEmpty && l.recapitulatif.count >= 2)
        #expect(l.exercices.count >= 5)
        #expect(!l.demonstration.etapes.isEmpty)
        var g = Partie(depart: try Position(fen: l.demonstration.fen))
        for e in l.demonstration.etapes { let ok = g.jouer(try #require(Coup(uci: e.coup))); #expect(ok); #expect(!e.texte.isEmpty) }
        for t in l.termes { #expect(Contenus.terme(t) != nil, "\(t)") }
        for e in l.exercices {
            #expect(!e.consigne.isEmpty && !e.explication.isEmpty)
            if let f = e.fen { _ = try Position(fen: f) }
            switch e.type {
            case .coup:
                var p = try #require(e.position)
                for a in e.acceptes ?? [] { #expect(p.estLegal(try #require(Coup(uci: a)))) }
                #expect(e.coups.count == e.solution?.count && e.coups.count % 2 == 1)
                for c in e.coups { #expect(p.estLegal(c)); p = p.apres(c) }
            case .cases: #expect(!e.casesAttendues.isEmpty && e.casesAttendues.count == e.cases?.count)
            case .qcm: #expect(e.choix!.indices.contains(e.bonne!))
            case .jouer: #expect(e.objectif != nil && e.coupsMax != nil && e.position != nil)
            }
        }
    }
    @Test func questionsDePlacement() {
        for d in DomainePlacement.allCases {
            #expect(d.lecons.allSatisfy { Contenus.lecon($0) != nil } && d.themes.allSatisfy { ThemesPuzzles.noms[$0] != nil }, "\(d)")
            #expect(!d.lecons.isEmpty || !d.themes.isEmpty)
            // De quoi répondre sans jamais revoir la même question pendant un test complet.
            if d.themes.isEmpty { #expect(QuestionPlacement.lecons(d, autour: 1000, exclus: []).count >= 15, "\(d)") }
        }
        let l = QuestionPlacement.lecons(.strategie, autour: 1400, exclus: [])
        #expect(l[0].difficulte == 1400 && Set(l.map(\.cle)).count == l.count && !QuestionPlacement.lecons(.strategie, autour: 1400, exclus: [l[0].cle]).contains { $0.cle == l[0].cle })
        #expect(DomainePlacement.suite(debutant: true).contains(.regles) && !DomainePlacement.suite(debutant: false).contains(.regles))
        // Chaque question est jouable : bonne réponse connue ou coup légal.
        for q in DomainePlacement.allCases.flatMap({ QuestionPlacement.lecons($0, autour: 1000, exclus: []) }) {
            if q.exercice.type == .qcm { #expect(q.exercice.bonne.map { (q.exercice.choix ?? []).indices.contains($0) } == true, "\(q.cle)") }
            else { #expect(q.exercice.coups.first.map { q.exercice.position?.estLegal($0) == true } == true, "\(q.cle)") }
        }
    }
    @Test func finalesOuverturesCelebres() throws {
        for f in Contenus.finales {
            _ = try Position(fen: f.fen)
            if let l = f.lecon { #expect(Contenus.lecon(l) != nil, "\(l)") }
        }
        for o in Contenus.ouvertures { for l in o.lignes { #expect(Partie(coupsUCI: l.coups) != nil); #expect(!l.notes.isEmpty) } }
        for p in Contenus.celebres { #expect(Partie(coupsUCI: p.coups) != nil && p.notes.count >= 4) }
        for l in ThemesPuzzles.lecons.values { #expect(Contenus.lecon(l) != nil, "\(l)") }
        for g in ThemesPuzzles.groupes { for t in g.themes { #expect(ThemesPuzzles.noms[t] != nil, "\(t)") } }
    }
}

let donnees = URL(filePath: #filePath).appending(path: "../../../../../App/Ressources/Donnees").standardized

struct BasesTests {
    @Test func puzzles() async throws {
        let b = try BasePuzzles(url: donnees.appending(path: "Puzzles.sqlite"))
        #expect(try await b.nombre() == 100_000)
        let connus = Set(try await b.themes().map(\.id))
        for g in ThemesPuzzles.groupes { for t in g.themes { #expect(connus.contains(t), "\(t)") } }
        var vus: Set<String> = []
        for c in stride(from: 400, through: 2700, by: 100) {
            for t in [nil, "fork", "rookEndgame"] {
                let p = try #require(try await b.tirer(autour: c, theme: t, exclus: vus))
                #expect(vus.insert(p.id).inserted)
                var q = p.avant
                #expect(p.coups.count >= 2 && p.coups.count % 2 == 0)
                for m in p.coups { #expect(q.estLegal(m)); q = q.apres(m) }
                if let t { #expect(try await b.themes(de: p).contains(t)) }
            }
        }
        let jour = try #require(try await b.duJour(9000))
        #expect(try await b.duJour(9000) == jour)
        #expect(try await b.duJour(9001) != jour)
        #expect(try await b.puzzle(id: jour.id) == jour)
    }
    @Test func ouvertures() async throws {
        let b = try BaseOuvertures(url: donnees.appending(path: "Ouvertures.sqlite"))
        for o in Contenus.ouvertures {
            for l in o.lignes {
                let r = try #require(try await b.reconnaitre(l.partie), "\(l.nom)")
                #expect(r.demiCoups >= 2)
            }
        }
        let g = Partie(coupsUCI: ["e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3", "a7a6"])!
        #expect(try await b.reconnaitre(g)?.ouverture.nom == "Défense sicilienne : variante Najdorf")
    }
}
