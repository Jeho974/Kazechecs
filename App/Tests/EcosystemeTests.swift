import CoreGraphics
import Foundation
import Progression
import Testing
@testable import KazEchecs

/// Version 1.4.0 : rappels, raccourcis et grand écran.
@Suite(.serialized) @MainActor struct EcosystemeTests {
    @Test func ancienRappelRepris() throws {
        func lire(_ j: String) throws -> Profil.Donnees { try JSONDecoder().decode(Profil.Donnees.self, from: Data(j.utf8)) }
        let a = try lire(#"{"rappel":true,"rappelHeure":7,"rappelMinute":15}"#)
        #expect(a.rappels == ["entrainement": .init(actif: true, heure: 7, minute: 15)])
        #expect(try lire(#"{"rappel":false}"#).rappels.isEmpty)
        // Le nouveau réglage l'emporte, même éteint. Les valeurs impossibles sont ignorées.
        var b = a; b.rappels["entrainement"]?.actif = false; b.rappels["puzzle"] = .init(actif: true, heure: 31); b.rappels["inconnu"] = .init(heure: 3)
        let c = try JSONDecoder().decode(Profil.Donnees.self, from: JSONEncoder().encode(b))
        #expect(c.rappels == ["entrainement": .init(actif: false, heure: 7, minute: 15)])
    }
    @Test func textesDesRappels() {
        func texte(_ t: TypeRappel, _ n: Int?) -> String { Rappels.texte(.init(type: t, date: .now, composants: .init(), nombre: n)).corps }
        #expect(texte(.revisions, 1) == "1 élément à revoir." && texte(.revisions, 3) == "3 éléments à revoir.")
        #expect(texte(.objectif, 1) == "Encore 1 puzzle pour l'atteindre.")
    }
    @Test func notificationTouchee() {
        let n = Navigateur.commun; defer { n.onglet = .accueil; n.puzzles = [] }
        Rappels.ouvrir("rappel-puzzle-2026-12-31"); #expect(n.onglet == .puzzles && n.puzzles == [.session(.jour)])
        Rappels.ouvrir("rappel-rapport-2026-12-31"); #expect(n.onglet == .accueil)
        Rappels.ouvrir("autre"); #expect(n.onglet == .accueil)
    }
    @Test func placementCoteACote() {
        // iPad 13 pouces en paysage : la hauteur limite l'échiquier. Fenêtre étroite : le texte garde 280 points.
        #expect(CoteACote.cote(CGSize(width: 1376, height: 900)).rounded() == 853)
        #expect(CoteACote.cote(CGSize(width: 1376, height: 700)) == 688)
        #expect(CoteACote.cote(CGSize(width: 700, height: 600)) == 420)
        // La place restante va aux éléments souples, sans dépasser leur maximum.
        #expect(CoteACote.hauteurs([(40, 40), (20, 60), (0, .infinity)], disponible: 400) == [40, 60, 300])
        #expect(CoteACote.hauteurs([(40, 40), (50, 50)], disponible: 60) == [40, 50])
    }
}
