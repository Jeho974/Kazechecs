import Coach
import Contenus
import Foundation
import PDFKit
import Progression
import ReglesEchecs
import Testing
@testable import KazEchecs

/// Version 1.3.0 : leçons validées, finales variées, statistiques et rapport.
@Suite(.serialized) @MainActor struct UniversiteTests {
    private final class Reperes {}
    private func exemples() throws -> [PartieJouee] {
        let u = try #require(Bundle(for: Reperes.self).url(forResource: "exemple", withExtension: "json"))
        return try JSONDecoder().decode([PartieJouee].self, from: Data(contentsOf: u))
    }

    @Test func leconValideePuisRevue() throws {
        let m = try Magasin.essai(), id = "fourchette"
        m.terminer(lecon: id, score: 0.8)
        #expect(m.lecons[id]?.valide == nil && m.cartes.isEmpty, "suivre une leçon ne suffit pas à la valider")
        m.valider(lecon: id, justes: 1, sur: 3)
        #expect(m.lecons[id]?.valide == nil && m.cartes["lecon-\(id)"]?.suivi.oublis == 1)
        m.valider(lecon: id, justes: 3, sur: 3)
        #expect(m.lecons[id]?.valide != nil && m.lecons[id]?.score == 0.8 && m.lecons[id]?.fois == 1)
        let c = try #require(m.cartes["lecon-\(id)"])
        #expect(!c.suivi.estDue() && c.suivi.estDue(.now + 2 * 86400))
        // La sauvegarde garde la validation et la révision.
        let n = try Magasin.essai()
        try n.restaurer(Sauvegarde.controler(m.sauvegarde()).sauvegarde)
        #expect(n.cartes["lecon-\(id)"] != nil && n.lecons[id]?.valide != nil)
    }
    @Test func finaleMaitrisee() throws {
        let m = try Magasin.essai()
        for _ in 0..<2 { m.noter(finale: "lucena", reussie: true) }
        m.noter(finale: "lucena", reussie: true, aidee: true)
        #expect(m.finales["lucena"]?.estMaitrisee == false && m.finales["lucena"]?.reussites == 3, "une réussite aidée ne compte pas")
        m.noter(finale: "lucena", reussie: true)
        #expect(m.finales["lucena"]?.estMaitrisee == true)
        m.noter(finale: "lucena", reussie: false)
        #expect(m.finales["lucena"]?.estMaitrisee == false)
        // Une finale enregistrée par la version 1.0.0 n'a pas de série.
        let j = Data(#"{"id":"lucena","date":0,"reussites":5,"essais":6}"#.utf8)
        #expect(try JSONDecoder().decode(FinaleFaite.self, from: j).estMaitrisee == false)
    }
    /// L'ouverture des niveaux ne dépend que des leçons de la version 1.0.0 : les ajouts ne referment rien.
    @Test func leconsDOrigine() {
        #expect(Contenus.lecons.count { !$0.estComplement } == 67)
        for n in NiveauParcours.allCases { #expect(Parcours.restantes(n) <= Int((Double(Contenus.lecons(n).count { !$0.estComplement }) * 0.7).rounded(.up)), "\(n)") }
    }
    @Test func indicesProgressifs() async throws {
        let f = try #require(Contenus.finales.first { $0.id == "lucena" }), d = DefiMoteur(f.position, objectif: f.objectif, coupsMax: f.coupsMax)
        #expect(d.aide == 0 && !d.aidee)
        d.demanderIndice()
        for _ in 0..<200 where d.indice == nil { try await Task.sleep(for: .milliseconds(50)) }
        #expect(d.aide == 1 && d.aidee && d.indice.map { f.position.estLegal($0) } == true && d.suite?.isEmpty == false)
        d.demanderIndice(); #expect(d.aide == 2)
        d.demanderIndice(); d.demanderIndice(); #expect(d.aide == 3)
        d.recommencer(); #expect(d.aide == 0 && !d.aidee && d.indice == nil)
    }
    @Test func tempsCompteUneSeuleFois() {
        var t = 0.0
        let c = Chronometre { t += $0 }, d = Date(timeIntervalSinceReferenceDate: 0)
        c.entrer(d); c.entrer(d + 60)
        c.sortir(d + 120); #expect(t == 0)
        c.suspendre(d + 180); #expect(t == 3)
        c.reprendre(d + 600); c.sortir(d + 720); #expect(t == 5)
        c.reprendre(d + 900); c.sortir(d + 960); #expect(t == 5, "aucun écran ouvert")
    }
    @Test func statistiquesDepuisLesParties() async throws {
        let l = try exemples(), p = await Comptes.parties(l), s = Statistiques(p, periode: .tout)
        #expect(p.count == l.count && s.total.parties == l.count && s.analysees.count == l.count)
        #expect(s.total.gagnees == l.count { $0.score == 1 } && s.nombre(.gaffe) == l.reduce(0) { n, x in n + (x.camp.flatMap { x.bilan?.nombre(.gaffe, $0) } ?? 0) })
        // Seuls les coups du joueur sont comptés.
        #expect(s.cases(.coups).values.reduce(0, +) == p.reduce(0) { $0 + ($1.coups?.count ?? 0) })
        #expect((s.tempsParCoup ?? 0) > 0 && !s.phases.isEmpty)
    }
    @Test func rapportEnPDF() async throws {
        let x = await Rapport.composer(decalage: 0), d = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: d) }
        let u = try #require(PDFRapport.ecrire(x, dossier: d)), pdf = try #require(PDFDocument(url: u))
        #expect(pdf.pageCount >= 1 && pdf.pageCount <= 6)
        #expect(pdf.page(at: 0)?.string?.contains("Temps d'entraînement") == true, "\(pdf.string?.prefix(200) ?? "")")
    }
}
