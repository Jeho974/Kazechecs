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
        #expect(l.validation.count == 3 && Set(l.revision(tour: 0)).count == 3 && l.revision(tour: 0) != l.revision(tour: 1))
        #expect(Set((0..<20).flatMap { l.revision(tour: $0) }).count == l.exercices.count { $0.type != .jouer } + (l.test?.count ?? 0))
        for e in l.exercices + (l.test ?? []) {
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
        for o in Contenus.ouvertures {
            #expect(!o.origine.isEmpty && !o.erreurs.isEmpty && o.cases.count >= 2 && o.cases.allSatisfy { Case($0) != nil } && !o.suite.isEmpty && !o.lignesUtiles.isEmpty, "\(o.id)")
            for p in o.parties { #expect(Contenus.celebres.contains { $0.id == p }, "\(p)") }
        }
        for p in Contenus.celebres {
            #expect(Partie(coupsUCI: p.coups) != nil && p.notes.count >= 4)
            // Les coups à retrouver sont ceux du vainqueur.
            #expect(!p.trouver.isEmpty && p.trouver.allSatisfy { $0 <= p.coups.count && ($0 % 2 == 1) == (p.resultat == "1-0") }, "\(p.id)")
        }
        for l in ThemesPuzzles.lecons.values { #expect(Contenus.lecon(l) != nil, "\(l)") }
        for g in ThemesPuzzles.groupes { for t in g.themes { #expect(ThemesPuzzles.noms[t] != nil, "\(t)") } }
    }
}

struct VariationsTests {
    @Test func arbre() {
        let o = Contenus.ouvertures.first { $0.id == "italienne" }!, a = ArbreVariantes(o.lignes), d = a.suites(apres: [])
        #expect(d.count == 1 && d[0].coup.uci == "e2e4" && d[0].lignes.count == o.lignes.count)
        // Suivre l'arbre depuis chaque ligne ramène toujours à elle.
        for (i, l) in a.lignes.enumerated() { for n in l.indices { #expect(a.suites(apres: Array(l.prefix(n))).contains { $0.coup == l[n] && $0.lignes.contains(i) }) } }
        #expect(a.suites(apres: a.lignes[0]).allSatisfy { !$0.lignes.contains(0) })
    }
    @Test func reponsesVariees() {
        var g = SystemRandomNumberGenerator()
        for o in Contenus.ouvertures where o.lignesUtiles.count > 1 {
            let a = ArbreVariantes(o.lignesUtiles)
            var vues: Set<Int> = []
            // Chaque partie parcourt une variante neuve tant qu'il en reste.
            for _ in a.lignes.indices {
                var j: [Coup] = []
                while let c = a.reponse(apres: j, vues: vues, &g) { j.append(c) }
                vues.formUnion(a.compatibles(j).filter { a.lignes[$0].count == j.count })
            }
            #expect(vues.count == a.lignes.count, "\(o.id)")
        }
    }
    @Test func rayons() {
        #expect(RayonRepertoire(camp: .blanc, coups: ["d2d4"]) == .blancs && RayonRepertoire(camp: .noir, coups: ["e2e4"]) == .contreE4)
        #expect(RayonRepertoire(camp: .noir, coups: ["d2d4"]) == .contreD4 && RayonRepertoire(camp: .noir, coups: ["c2c4"]) == .contreAutres)
    }
    @Test func finalesVariees() throws {
        var g = SystemRandomNumberGenerator()
        for f in Contenus.finales {
            let p = f.position, s = VariantesFinale.symetrique(p), c = VariantesFinale.autreCouleur(p)
            #expect((try? s.valider()) != nil && (try? c.valider()) != nil, "\(f.id)")
            #expect(s.coupsLegaux().count == p.coupsLegaux().count && c.coupsLegaux().count == p.coupsLegaux().count && c.trait == p.trait.adverse, "\(f.id)")
            #expect(VariantesFinale.symetrique(s).placementFEN == p.placementFEN)
            if let r = VariantesFinale.aleatoire(p, &g) {
                #expect(r.trait == p.trait && r.pieces.map(\.1.lettreFEN).sorted() == p.pieces.map(\.1.lettreFEN).sorted() && !r.echec, "\(f.id)")
                #expect(r.masque(.pion) == p.masque(.pion))
            }
        }
        // Les mats élémentaires doivent toujours offrir une nouvelle position.
        for f in Contenus.finales where f.objectif == .mat && f.position.masque(.pion) == 0 { #expect(VariantesFinale.aleatoire(f.position, &g) != nil, "\(f.id)") }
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
