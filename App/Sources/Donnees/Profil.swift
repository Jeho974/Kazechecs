import Foundation
import Observation
import Progression

/// Profil du joueur : classements, niveau du parcours, objectifs et badges.
@Observable
final class Profil {
    static let commun = Profil()

    struct Donnees: Codable, Equatable {
        var accueilFait = false
        var puzzles = Glicko2(classement: 900)
        var meilleurPuzzles = 900.0
        var jeu = Glicko2(classement: 900)
        /// Niveau du parcours le plus élevé ouvert (1…6).
        var niveauOuvert = 1
        var dureeSeance = 20
        var objectifPuzzles = 5
        var recordCourse = 0
        var recordSurvie = 0
        var recordCases = 0
        var recordCouleurs = 0
        var badges: [String: Date] = [:]
        var rappel = false
        var rappelHeure = 18
        var rappelMinute = 30
        var dernierPuzzleDuJour = 0
        var pseudoLichess = ""
        var pseudoChesscom = ""
    }
    var d: Donnees { didSet { if let j = try? JSONEncoder().encode(d) { UserDefaults.standard.set(j, forKey: "profil") } } }

    private init() {
        d = UserDefaults.standard.data(forKey: "profil").flatMap { try? JSONDecoder().decode(Donnees.self, from: $0) } ?? Donnees()
    }

    /// Niveau estimé, transmis à Maia pour ses prédictions.
    var elo: Int { Int(min(max(d.jeu.classement, 600), 2600)) }

    func puzzle(classement: Int, reussi: Bool) {
        d.puzzles = d.puzzles.apres(puzzle: classement, reussi: reussi)
        d.meilleurPuzzles = max(d.meilleurPuzzles, d.puzzles.classement)
    }
    func partie(contre niveau: Int, score: Double) {
        d.jeu = d.jeu.apres([.init(classement: Double(niveau), deviation: 60, score: score)])
    }
}
