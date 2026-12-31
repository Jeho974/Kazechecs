import Coach
import Contenus
import Foundation
import Moteurs
import Observation
import Progression
import ReglesEchecs

/// Lance les bilans de partie et transforme les erreurs du joueur en révisions.
@Observable
final class Bilans {
    static let commun = Bilans()
    /// Avancement (0…1) de la partie en cours d'analyse.
    private(set) var progression: [String: Double] = [:]
    private(set) var erreurs: [String: String] = [:]
    private var taches: [String: Task<Void, Never>] = [:]

    enum Effort: Int, CaseIterable, Identifiable {
        case rapide = 150_000, normal = 400_000, pousse = 1_500_000
        var id: Int { rawValue }
        var nom: String { switch self { case .rapide: String(localized: "Rapide"); case .normal: String(localized: "Normale"); case .pousse: String(localized: "Poussée") } }
    }

    func lancer(_ p: PartieJouee, effort: Effort = .normal) {
        guard taches[p.id] == nil else { return }
        // Un seul moteur à la fois : une nouvelle analyse remplace la précédente.
        for (k, t) in taches { t.cancel(); taches[k] = nil; progression[k] = nil }
        progression[p.id] = 0; erreurs[p.id] = nil
        let g = p.partie, id = p.id, elo = Profil.commun.elo
        taches[id] = Task {
            defer { progression[id] = nil; taches[id] = nil }
            do {
                let n = try await Bases.ouvertures?.reconnaitre(g)
                let suivi: @Sendable (Double) -> Void = { v in Task { @MainActor in if Bilans.commun.progression[id] != nil { Bilans.commun.progression[id] = v } } }
                let niveaux: [Couleur: Int] = [.blanc: p.camp == .noir ? p.niveauAdverse ?? elo : elo, .noir: p.camp == .blanc ? p.niveauAdverse ?? elo : elo]
                let b = try await Analyste(moteur: Regie.commune.stockfish, humain: MaiaEnFond(), evaluer: { try await Regie.commune.evaluerEnFond($0, limite: $1) })
                    .analyser(g, limite: .noeuds(effort.rawValue), theorie: n?.demiCoups ?? 0, elo: niveaux.mapValues { min(max($0, 600), 2600) }, progression: suivi)
                try Task.checkCancellation()
                var q = Magasin.commun.parties.first { $0.id == id } ?? p
                q.bilan = BilanEnregistre(b, depart: g.depart)
                if let n { q.eco = n.ouverture.eco; q.ouverture = n.ouverture.nom }
                Magasin.commun.enregistrer(q)
                Self.creerRevisions(q)
                Badges.verifier()
            } catch is CancellationError {
            } catch { erreurs[id] = error.localizedDescription }
        }
    }
    func annuler(_ id: String) { taches[id]?.cancel() }

    /// Les erreurs et gaffes du joueur deviennent des positions à rejouer.
    private static func creerRevisions(_ p: PartieJouee) {
        guard let camp = p.camp, let b = p.bilan else { return }
        let g = p.partie
        for c in b.coups where b.couleur(c) == camp && (c.qualite == .erreur || c.qualite == .gaffe) {
            guard let m = c.meilleure.first else { continue }
            let id = "erreur-\(p.id)-\(c.indice)"
            guard Magasin.commun.cartes[id] == nil else { continue }
            Magasin.commun.enregistrer(Revision(id: id, sujet: .erreur(fen: g.positions[c.indice].fen, solution: [m], theme: c.theme, partie: p.id), suivi: CarteRevision()))
        }
    }
}

/// Analyse en direct d'une position, relancée à chaque changement.
@Observable
final class AnalyseDirecte {
    private(set) var lignes: [LigneAnalyse] = []
    private(set) var position: Position = .initiale
    private(set) var erreur: String?
    private(set) var enCours = false
    var nombreDeLignes = 3 { didSet { if enCours, let p = partie { analyser(p) } } }
    private var partie: Partie?
    private var tache: Task<Void, Never>?

    /// Du point de vue des Blancs.
    var evaluation: Evaluation? {
        if position.estMat { return Evaluation(centipions: position.trait == .blanc ? -30000 : 30000, mat: 0) }
        if position.estPat || position.materielInsuffisant { return Evaluation(centipions: 0) }
        return lignes.first?.evaluation.pourBlancs(trait: position.trait)
    }
    var vitesse: Int { lignes.first?.noeudsParSeconde ?? 0 }
    var profondeur: Int { lignes.first?.profondeur ?? 0 }

    func analyser(_ g: Partie) {
        arreter()
        partie = g; position = g.position; lignes = []; erreur = nil
        guard !g.position.coupsLegaux().isEmpty else { return }
        enCours = true
        let n = nombreDeLignes
        tache = Task { [weak self] in
            // Laisse passer un défilement rapide des coups.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            await Regie.commune.occuper()
            defer { Task { await Regie.commune.relacher() } }
            do {
                // Arrêt naturel au bout d'une minute : inutile de chauffer l'iPhone.
                let flux = try await Regie.commune.analyser(g, limite: .duree(.seconds(60)), multiPV: n)
                var recues: [Int: LigneAnalyse] = [:], dernier = ContinuousClock.now - .seconds(1)
                for await e in flux {
                    guard !Task.isCancelled else { return }
                    guard case .ligne(let l) = e, l.estExacte || recues[l.rang] == nil else { continue }
                    recues[l.rang] = l
                    // Huit rafraîchissements par seconde suffisent : l'échiquier reste fluide.
                    if ContinuousClock.now - dernier > .milliseconds(120) || l.rang == n {
                        self?.lignes = recues.values.sorted { $0.rang < $1.rang }
                        dernier = .now
                    }
                }
                if !Task.isCancelled { self?.lignes = recues.values.sorted { $0.rang < $1.rang }; self?.enCours = false }
            } catch is CancellationError {
            } catch { self?.erreur = error.localizedDescription; self?.enCours = false }
        }
    }
    func arreter() { tache?.cancel(); tache = nil; enCours = false }
}
