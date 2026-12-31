import Coach
import Observation
import ReglesEchecs
import SwiftUI

enum Onglet: Hashable { case accueil, jouer, apprendre, puzzles, analyse }

nonisolated enum RouteJeu: Hashable {
    case config(String?), position(String), editeur, aveugle, partie(SessionPartie.Config, UUID), reprise
}
nonisolated enum RouteApprendre: Hashable {
    case lecon(String), validation(String), revisionLecons, finale(String), finales, ouvertures, ouverture(String), arbre(String), repertoire, revisionOuvertures, celebres, celebre(String), trouver(String), vision, glossaire(String?), placement
    case profil, competence(Competence), habitudes, faiblesse(Faiblesse)
}
nonisolated enum RoutePuzzles: Hashable { case session(ModePuzzles), themes, mesErreurs, erreurs(FiltreErreurs) }
nonisolated enum RouteAnalyse: Hashable { case bilan(String), libre(String?), pgn(String), editeur, importer, bibliotheque, coach(CibleCoach) }

/// Onglet affiché et pile de chaque onglet : permet à l'accueil d'ouvrir n'importe quel écran.
@Observable
final class Navigateur {
    static let commun = Navigateur()
    /// Séance demandée par un raccourci : l'accueil la lance dès qu'il est affiché.
    var demandeSeance = false
    var onglet = Onglet.accueil
    var jouer: [RouteJeu] = []
    var apprendre: [RouteApprendre] = []
    var puzzles: [RoutePuzzles] = []
    var analyse: [RouteAnalyse] = []

    func ouvrir(_ r: RouteJeu) { jouer = [r]; onglet = .jouer }
    func ouvrir(_ r: RouteApprendre) { apprendre = [r]; onglet = .apprendre }
    func ouvrir(_ r: RoutePuzzles) { puzzles = [r]; onglet = .puzzles }
    func ouvrir(_ r: RouteAnalyse) { analyse = [r]; onglet = .analyse }
}
