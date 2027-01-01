import Contenus
import Foundation
import Moteurs
import ReglesEchecs

/// Point d'accès unique aux moteurs : une seule recherche lourde à la fois, mémoire rendue à la demande.
actor Regie {
    static let commune = Regie()

    let stockfish: MoteurStockfish
    private let maiaLeger: MoteurMaia
    private let maiaComplet: MoteurMaia

    init() {
        let r = Bundle.main.bundleURL.appending(path: "Reseaux")
        stockfish = MoteurStockfish(reseau: r.appending(path: MoteurStockfish.nomReseau))
        maiaLeger = MoteurMaia(url: r.appending(path: "Maia3-5M.mlmodelc"), modele: .leger)
        maiaComplet = MoteurMaia(url: r.appending(path: "Maia3-23M.mlmodelc"), modele: .complet)
    }

    nonisolated func identiteMaia(_ m: MoteurMaia.Modele) -> IdentiteMoteur { (m == .complet ? maiaComplet : maiaLeger).identite }
    nonisolated static var modeleMaia: MoteurMaia.Modele {
        UserDefaults.standard.string(forKey: "modeleMaia").flatMap(MoteurMaia.Modele.init) ?? .complet
    }
    var maia: MoteurMaia { Self.modeleMaia == .complet ? maiaComplet : maiaLeger }
    func maia(_ m: MoteurMaia.Modele) -> MoteurMaia { m == .complet ? maiaComplet : maiaLeger }

    /// Profil de calcul ; `nil` si le joueur a fixé lui-même les cœurs et la mémoire.
    nonisolated static var profilChoisi: ProfilCalcul? {
        let d = UserDefaults.standard
        if let s = d.string(forKey: "profilCalcul") { return ProfilCalcul(rawValue: s) }
        // Réglages personnels de la version 1.0 : ils sont gardés.
        return d.object(forKey: "threads") == nil && d.object(forKey: "hachage") == nil ? .equilibre : nil
    }
    nonisolated static var threadsChoisis: Int { UserDefaults.standard.object(forKey: "threads") as? Int ?? 2 }
    nonisolated static var hachageChoisi: Int { UserDefaults.standard.object(forKey: "hachage") as? Int ?? 64 }

    /// Réglages demandés, réduits si l'iPhone chauffe ou économise sa batterie.
    nonisolated static func reglages(multiPV: Int = 1) -> ReglagesMoteur {
        let p = ProcessInfo.processInfo
        var r = profilChoisi?.reglages(coeurs: p.activeProcessorCount, memoire: p.physicalMemory) ?? ReglagesMoteur(threads: threadsChoisis, hachage: hachageChoisi)
        r.multiPV = multiPV
        return r.adaptes(chaleur: p.chaleur, economie: p.isLowPowerModeEnabled)
    }

    // MARK: Premier plan et arrière-plan

    /// Recherches demandées par l'écran affiché ; les bilans leur cèdent la place.
    private var occupants = 0
    private var suspendue = false
    /// Change dès qu'une recherche de fond a pu être interrompue : son résultat est alors refait.
    private var generation = 0

    func occuper() { occupants += 1; generation += 1 }
    func relacher() { occupants -= 1 }
    private func attendreLibre() async throws {
        while occupants > 0 || suspendue { try await Task.sleep(for: .milliseconds(150)) }
        try Task.checkCancellation()
    }

    /// Analyse continue ; annuler la lecture du flux arrête le moteur. À encadrer par `occuper` et `relacher`.
    func analyser(_ g: Partie, limite: LimiteRecherche = .infinie, multiPV: Int = 1) async throws -> AsyncStream<EvenementMoteur> {
        await stockfish.regler(Self.reglages(multiPV: multiPV))
        return try await stockfish.analyser(g, limite: limite)
    }
    func evaluer(_ g: Partie, limite: LimiteRecherche = .noeuds(300_000), multiPV: Int = 1) async throws -> ResultatAnalyse {
        occuper(); defer { relacher() }
        await stockfish.regler(Self.reglages(multiPV: multiPV))
        return try await stockfish.resultat(g, limite: limite)
    }
    func predire(_ g: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia {
        occuper(); defer { relacher() }
        await stockfish.arreter()
        return try await maia.predire(g, elo: elo, eloAdverse: eloAdverse)
    }
    func decider(_ a: Adversaire, _ g: Partie, eloJoueur: Int, restant: Duration?, increment: Duration) async throws -> Joueur.Decision {
        occuper(); defer { relacher() }
        await stockfish.arreter()
        return try await Joueur(humain: maia, stockfish: stockfish, reglages: Self.reglages()).decider(a, g, eloJoueur: eloJoueur, restant: restant, increment: increment)
    }

    /// Recherche de fond, recommencée si une autre l'a interrompue.
    func evaluerEnFond(_ g: Partie, limite: LimiteRecherche) async throws -> ResultatAnalyse {
        while true {
            try await attendreLibre()
            let n = generation
            await stockfish.regler(Self.reglages(multiPV: 2))
            do {
                let r = try await stockfish.resultat(g, limite: limite)
                if n == generation { return r }
            } catch { if n == generation { throw error } }
        }
    }
    func predireEnFond(_ g: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia {
        try await attendreLibre()
        return try await maia.predire(g, elo: elo, eloAdverse: eloAdverse)
    }

    /// Passage en arrière-plan : toute recherche s'arrête.
    func suspendre() async { suspendue = true; generation += 1; await stockfish.arreter() }
    func reveiller() { suspendue = false }
    /// Alerte mémoire : les réseaux seront rechargés au prochain besoin.
    func liberer() async {
        generation += 1
        await stockfish.liberer()
        await maiaLeger.liberer()
        await maiaComplet.liberer()
    }
}

/// Maia pour les bilans : attend que l'écran affiché n'ait plus besoin des moteurs.
nonisolated struct MaiaEnFond: PredicteurHumain {
    func predire(_ partie: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia {
        try await Regie.commune.predireEnFond(partie, elo: elo, eloAdverse: eloAdverse)
    }
}

/// Bases en lecture seule du bundle.
enum Bases {
    static let puzzles = try? BasePuzzles(url: Bundle.main.url(forResource: "Puzzles", withExtension: "sqlite")!)
    static let ouvertures = try? BaseOuvertures(url: Bundle.main.url(forResource: "Ouvertures", withExtension: "sqlite")!)
}
