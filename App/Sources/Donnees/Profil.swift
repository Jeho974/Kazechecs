import Foundation
import Observation
import Progression

/// Profil du joueur : classements, niveau du parcours, objectifs et badges.
@Observable
final class Profil {
    static let commun = Profil()

    nonisolated struct Donnees: Codable, Equatable {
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
        var objectif: ObjectifJoueur?
        /// Dernier test de placement terminé.
        var placement: PlacementFait?
        /// Lundi de la dernière semaine dont le rapport a été ouvert.
        var dernierRapport = ""
        /// Rappels choisis, par type. Remplace l'ancien rappel unique, encore lu dans les anciennes sauvegardes.
        var rappels: [String: ReglageRappel] = [:]
    }
    var d: Donnees { didSet { if let j = try? JSONEncoder().encode(d) { reglages.set(j, forKey: "profil") } } }

    private let reglages: UserDefaults
    init(_ u: UserDefaults = .standard) {
        reglages = u
        let brut = u.data(forKey: "profil")
        let lu = brut.flatMap { try? JSONDecoder().decode(Donnees.self, from: $0) }
        // Un profil illisible est mis de côté plutôt qu'écrasé.
        if let brut, lu == nil { u.set(brut, forKey: "profil-illisible") }
        d = lu ?? Donnees()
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

nonisolated extension Profil.Donnees {
    /// Chaque champ est lu séparément : un champ ajouté par une mise à jour, ou abîmé, prend sa valeur par défaut sans perdre les autres.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func lire<T: Decodable>(_ k: CodingKeys, _ x: inout T) { if let v = try? c.decode(T.self, forKey: k) { x = v } }
        self.init()
        lire(.accueilFait, &accueilFait)
        lire(.puzzles, &puzzles)
        lire(.meilleurPuzzles, &meilleurPuzzles)
        lire(.jeu, &jeu)
        lire(.niveauOuvert, &niveauOuvert)
        lire(.dureeSeance, &dureeSeance)
        lire(.objectifPuzzles, &objectifPuzzles)
        lire(.recordCourse, &recordCourse)
        lire(.recordSurvie, &recordSurvie)
        lire(.recordCases, &recordCases)
        lire(.recordCouleurs, &recordCouleurs)
        lire(.badges, &badges)
        lire(.rappel, &rappel)
        lire(.rappelHeure, &rappelHeure)
        lire(.rappelMinute, &rappelMinute)
        lire(.dernierPuzzleDuJour, &dernierPuzzleDuJour)
        lire(.pseudoLichess, &pseudoLichess)
        lire(.pseudoChesscom, &pseudoChesscom)
        lire(.dernierRapport, &dernierRapport)
        if c.contains(.rappels) { lire(.rappels, &rappels); rappels = rappels.filter { TypeRappel(rawValue: $0.key) != nil && $0.value.estValide } }
        else if rappel { rappels[TypeRappel.entrainement.rawValue] = .init(actif: true, heure: min(max(rappelHeure, 0), 23), minute: min(max(rappelMinute, 0), 59)) }
        objectif = try? c.decodeIfPresent(ObjectifJoueur.self, forKey: .objectif)
        placement = try? c.decodeIfPresent(PlacementFait.self, forKey: .placement)
        for k in [\Self.puzzles, \.jeu] where !self[keyPath: k].estValide { self[keyPath: k] = Glicko2(classement: 900) }
        niveauOuvert = min(max(niveauOuvert, 1), 6); objectifPuzzles = min(max(objectifPuzzles, 1), 200); dureeSeance = min(max(dureeSeance, 5), 120)
    }
}
