import Contenus
import Observation
import SwiftUI

struct Badge: Identifiable {
    let id: String
    let nom: LocalizedStringKey
    let detail: LocalizedStringKey
    let symbole: String
    let obtenu: () -> Bool
}

@Observable
final class Badges {
    static let commun = Badges()
    /// Badge à annoncer.
    var nouveau: Badge?

    static let tous: [Badge] = [
        Badge(id: "premiere", nom: "Premier pas", detail: "Terminer une partie", symbole: "figure.walk") { !m.parties.isEmpty },
        Badge(id: "victoire", nom: "Première victoire", detail: "Battre un adversaire sans coach", symbole: "flag.fill") { m.parties.contains { $0.score == 1 && !$0.coach && $0.adversaire != nil } },
        Badge(id: "lecon10", nom: "Curieux", detail: "Terminer 10 leçons", symbole: "book.fill") { m.lecons.count >= 10 },
        Badge(id: "lecon30", nom: "Studieux", detail: "Terminer 30 leçons", symbole: "books.vertical.fill") { m.lecons.count >= 30 },
        Badge(id: "parcours", nom: "Parcours complet", detail: "Terminer toutes les leçons", symbole: "graduationcap.fill") { m.lecons.count >= Contenus.lecons.count },
        Badge(id: "puzzle50", nom: "Œil vif", detail: "Réussir 50 puzzles", symbole: "eye.fill") { m.puzzles.count { $0.reussi } >= 50 },
        Badge(id: "puzzle500", nom: "Tacticien", detail: "Réussir 500 puzzles", symbole: "bolt.fill") { m.puzzles.count { $0.reussi } >= 500 },
        Badge(id: "serie7", nom: "Une semaine", detail: "7 jours d'affilée", symbole: "calendar") { m.serie >= 7 },
        Badge(id: "serie30", nom: "Un mois", detail: "30 jours d'affilée", symbole: "calendar.badge.checkmark") { m.serie >= 30 },
        Badge(id: "finales", nom: "Technicien", detail: "Réussir toutes les finales", symbole: "crown.fill") { Contenus.finales.allSatisfy { (m.finales[$0.id]?.reussites ?? 0) > 0 } },
        Badge(id: "precision", nom: "Partie propre", detail: "90 % de précision en 20 coups ou plus", symbole: "scope") { m.parties.contains { p in p.nombreDeCoups >= 20 && (p.camp.flatMap { p.bilan?.precision($0) } ?? 0) >= 90 } },
        Badge(id: "revision", nom: "Mémoire longue", detail: "Ancrer 20 cartes de révision", symbole: "brain.fill") { m.cartes.values.count { $0.suivi.estAcquise } >= 20 },
    ]
    private static var m: Magasin { .commun }

    static func verifier() {
        for b in tous where Profil.commun.d.badges[b.id] == nil && b.obtenu() {
            Profil.commun.d.badges[b.id] = .now
            commun.nouveau = b
            Retours.commun.jouer(.badge)
        }
    }
}
