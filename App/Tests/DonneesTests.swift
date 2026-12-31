import Foundation
import Moteurs
import Progression
import ReglesEchecs
import SwiftData
import Testing
import UIKit
@testable import KazEchecs

/// Progression, sauvegarde et moteurs réels dans l'app.
@MainActor struct DonneesTests {
    private func magasin() throws -> Magasin { Magasin(conteneur: try ModelContainer(for: Fiche.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))) }
    private func partie(_ id: String) -> PartieJouee {
        PartieJouee(id: id, blancs: "Toi", noirs: "Zoé", camp: .blanc, adversaire: "zoe", niveauAdverse: 600, coups: "e2e4 e7e5 d1h5 b8c6 f1c4 g8f6 h5f7", resultat: .blancs, raison: .mat, cadence: "5 + 0", categorie: "blitz")
    }

    @Test func enregistreEtRestaure() throws {
        let m = try magasin()
        m.enregistrer(partie("a"))
        m.terminer(lecon: "fourchette", score: 0.8); m.terminer(lecon: "fourchette", score: 0.6)
        m.enregistrer(PuzzleFait(puzzle: "x", classement: 1200, reussi: false, themes: ["fork"], mode: "adaptatif", classementApres: 890))
        m.enregistrer(Revision(id: "puzzle-x", sujet: .puzzle("x"), suivi: CarteRevision()))
        m.noter(finale: "lucena", reussie: true)
        #expect(m.serie == 1 && m.cartesDues().count == 1 && m.lecons["fourchette"]?.score == 0.8 && m.lecons["fourchette"]?.fois == 2)
        let d = try m.sauvegarde()
        let n = try magasin()
        n.enregistrer(partie("b"))
        try n.restaurer(d)
        #expect(n.parties == m.parties && n.puzzles.count == 1 && n.cartes.count == 1 && n.finales["lucena"]?.reussites == 1 && n.jours.count == 1)
        #expect(throws: (any Error).self) { try n.restaurer(Data("{}".utf8)) }
        #expect(n.parties.count == 1)
    }
    @Test func pgnAllerRetour() throws {
        let p = partie("a"), t = ArbrePartie(p).pgn()
        let q = PartieJouee(arbre: try LecteurPGN.lire(t))
        #expect(q.coups == p.coups && q.resultat == .blancs && q.blancs == "Toi" && q.partie.position.estMat)
        #expect(Calendar.current.isDate(q.date, inSameDayAs: p.date))
    }
    @Test func reseauxPresents() {
        #expect(Bases.puzzles != nil && Bases.ouvertures != nil)
        #expect(Bundle.main.url(forResource: "LICENSE", withExtension: nil) != nil)
        for r in Retour.allCases { #expect(Bundle.main.url(forResource: r.rawValue, withExtension: "wav") != nil) }
        for a in JeuPieces.allCases { for t in TypePiece.allCases { for c in Couleur.allCases { #expect(UIImage(named: a.image(Piece(t, c))) != nil) } } }
        for b in Badges.tous { #expect(UIImage(systemName: b.symbole) != nil, "\(b.symbole)") }
        for a in Adversaire.tous { #expect(UIImage(systemName: a.symbole) != nil, "\(a.symbole)") }
    }
    /// Un bilan de fond est interrompu par une recherche prioritaire, puis refait en entier.
    @Test func leBilanCedeLaPlace() async throws {
        let g = Partie(), limite = LimiteRecherche.profondeur(18)
        async let fond = Regie.commune.evaluerEnFond(g, limite: limite)
        try await Task.sleep(for: .milliseconds(30))
        let devant = try await Regie.commune.evaluer(g, limite: .noeuds(20_000))
        #expect(devant.meilleur != nil)
        let r = try await fond
        // Une recherche interrompue n'atteindrait pas la profondeur demandée.
        #expect(r.lignes.map(\.profondeur) == [18, 18])
    }
    @Test func maiaRepondDansLApp() async throws {
        for m in MoteurMaia.Modele.allCases {
            let p = try await Regie.commune.maia(m).predire(Partie(), elo: 1500, eloAdverse: 1500)
            #expect(p.candidats.count == 20 && p.probabilite(Coup(uci: "e2e4")!) > 0.2)
        }
    }
    /// SwiftUI résout les couleurs hors du fil principal pendant les animations : aucune isolation ne doit l'interdire.
    @Test func couleursResoluesHorsDuFilPrincipal() async {
        let c = UIColor(Palette.carte)
        let (clair, sombre) = await Task.detached {
            (c.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)), c.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
        }.value
        #expect(clair != sombre)
    }
    @Test func distancesDuCavalier() {
        #expect(CavalierVue.distance(Case("a1")!, Case("b3")!) == 1)
        #expect(CavalierVue.distance(Case("a1")!, Case("h8")!) == 6)
        #expect(CavalierVue.distance(Case("a1")!, Case("b2")!) == 4)
    }
}
