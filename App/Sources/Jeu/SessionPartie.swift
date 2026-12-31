import Coach
import Contenus
import Foundation
import Moteurs
import Observation
import Progression
import ReglesEchecs

/// Une partie en cours, contre un adversaire ou à deux, avec sa pendule, son coach et sa sauvegarde automatique.
@Observable
final class SessionPartie: Identifiable {
    nonisolated struct Config: Codable, Hashable {
        /// `nil` : deux joueurs sur le même iPhone.
        var adversaire: String?
        /// Niveau de Stockfish (1…10) pour l'adversaire « stockfish ».
        var niveauStockfish: Int?
        var camp: Couleur = .blanc
        var cadence: Cadence?
        var coach = false
        var fen: String?
        var retournement = false
        /// Pièces masquées.
        var aveugle = false
        var depart: Position { fen.flatMap { try? Position(fen: $0) } ?? .initiale }
    }
    nonisolated struct Sauvegarde: Codable {
        var id: String
        var config: Config
        var partie: Partie
        var pendule: Pendule?
        var date: Date
        var assistee: Bool
    }
    struct Alerte: Identifiable { let id = UUID(); var coup: Coup; var titre: String; var texte: String }

    let id: String
    let config: Config
    let adversaire: Adversaire?
    private(set) var partie: Partie
    private(set) var pendule: Pendule?
    private(set) var fin: FinDePartie?
    private(set) var reflechit = false
    private(set) var verifie = false
    private(set) var erreur: String?
    private(set) var ouverture: NomOuverture?
    var precoup: Coup?
    var alerte: Alerte?
    /// Demi-coup affiché ; `nil` pour la position actuelle.
    var vu: Int?

    // Coach
    private(set) var indice: String?
    private(set) var palier: Explicateur.Palier?
    private(set) var flecheIndice: Coup?
    private var analyse: ResultatAnalyse?
    private var analysee: Position.Cle?
    /// Une aide a été utilisée : la partie ne compte pas dans le classement.
    private(set) var assistee = false
    private(set) var partieEnregistree: PartieJouee?
    private(set) var message: String?

    private var tache: Task<Void, Never>?
    private var tacheCoach: Task<ResultatAnalyse?, Never>?
    private var battement: Task<Void, Never>?
    private var avertiTemps = false
    private var debutActivite = Date.now

    init(_ c: Config) {
        id = UUID().uuidString; config = c
        adversaire = Self.adversaire(c)
        partie = Partie(depart: c.depart)
        pendule = c.cadence.map(Pendule.init)
        assistee = c.coach
    }
    init(_ s: Sauvegarde) {
        id = s.id; config = s.config; partie = s.partie; pendule = s.pendule; assistee = s.assistee
        adversaire = Self.adversaire(s.config)
    }

    static func adversaire(_ c: Config) -> Adversaire? {
        if let n = c.niveauStockfish { return .stockfish(n) }
        return Adversaire.tous.first { $0.id == c.adversaire }
    }

    // MARK: État

    var position: Position { vu.map { partie.positions[$0] } ?? partie.position }
    var dernierCoup: Coup? { let n = vu ?? partie.coups.count; return n > 0 ? partie.coups[n - 1] : nil }
    var enDirect: Bool { vu == nil }
    var aDeux: Bool { adversaire == nil }
    var auJoueur: Bool { fin == nil && (aDeux || partie.position.trait == config.camp) }
    var camps: Set<Couleur> {
        guard fin == nil, enDirect, !verifie, alerte == nil else { return [] }
        return aDeux ? [partie.position.trait] : [config.camp]
    }
    var orientation: Couleur { aDeux && config.retournement ? partie.position.trait : config.camp }
    func nom(_ c: Couleur) -> String {
        guard let adversaire else { return c.nom }
        return c == config.camp ? String(localized: "Toi") : adversaire.nom
    }
    var nulleReclamable: RaisonFin? { auJoueur ? partie.nulleReclamable : nil }
    var peutReprendre: Bool { config.coach && fin == nil && !verifie && partie.coups.count >= (aDeux ? 1 : config.camp == partie.depart.trait ? 1 : 2) }

    // MARK: Déroulement

    /// (Re)lance la pendule et l'adversaire : au début, à la reprise ou au retour au premier plan.
    func activer() {
        guard fin == nil else { return }
        debutActivite = .now
        if partie.coups.isEmpty { Retours.commun.jouer(.debut) }
        // La pendule part au premier coup, sauf reprise.
        if pendule != nil, !partie.coups.isEmpty, alerte == nil { pendule!.demarrer(partie.position.trait) }
        lancerBattement()
        if !auJoueur { repondre() } else { preparerCoach() }
        nommerOuverture()
    }
    func suspendre() {
        tache?.cancel(); tacheCoach?.cancel(); battement?.cancel()
        reflechit = false; verifie = false
        pendule?.suspendre()
        noterDuree()
        sauvegarder()
    }
    private func noterDuree() {
        let m = min(180, Date.now.timeIntervalSince(debutActivite) / 60)
        if m > 0.1 { Magasin.commun.noter { $0.minutes += m } }
        debutActivite = .now
    }

    func jouer(_ c: Coup) {
        guard auJoueur, enDirect, !verifie, partie.position.estLegal(c) else { return }
        effacerIndice()
        if config.coach { verifier(c) } else { appliquer(c); suite() }
    }
    private func appliquer(_ c: Coup) {
        let p = partie.position
        guard partie.jouer(c) else { return }
        Retours.commun.jouer(c, dans: p)
        if pendule != nil { pendule!.coupJoue(par: p.trait) }
        nommerOuverture()
        sauvegarder()
    }
    private func suite() {
        if let f = partie.finAutomatique { terminer(f); return }
        if auJoueur {
            if let c = precoup {
                precoup = nil
                if partie.position.estLegal(c) { jouer(c); return }
            }
            preparerCoach()
        } else { repondre() }
    }

    private func repondre() {
        guard let adversaire, fin == nil else { return }
        tache?.cancel(); tacheCoach?.cancel()
        reflechit = true; erreur = nil
        let g = partie, camp = g.position.trait
        let restant = pendule.map { Duration.seconds($0.restant(camp)) }
        let increment = Duration.seconds(config.cadence?.increment ?? 0)
        tache = Task { [weak self] in
            let debut = ContinuousClock.now
            do {
                let d = try await Regie.commune.decider(adversaire, g, eloJoueur: Profil.commun.elo, restant: restant, increment: increment)
                let attente = d.reflexion - (ContinuousClock.now - debut)
                if attente > .zero, !Essais.actifs { try await Task.sleep(for: attente) }
                try Task.checkCancellation()
                guard let self, self.fin == nil, self.partie == g else { return }
                self.reflechit = false
                if self.vu != nil { self.vu = nil }
                self.appliquer(d.coup)
                self.suite()
            } catch is CancellationError {
            } catch {
                guard let self, self.partie == g else { return }
                self.reflechit = false
                self.erreur = error.localizedDescription
                self.pendule?.suspendre()
            }
        }
    }
    func reessayer() { activer() }

    private func lancerBattement() {
        battement?.cancel()
        guard pendule != nil else { return }
        battement = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.fin == nil else { return }
                self.surveillerPendule()
            }
        }
    }
    private func surveillerPendule() {
        guard let p = pendule else { return }
        if let c = p.tombee() {
            pendule!.suspendre()
            let gagne = partie.position.peutMater(c.adverse)
            terminer(FinDePartie(gagne ? .victoire(c.adverse) : .nulle, gagne ? .temps : .tempsSansMateriel))
        } else if !avertiTemps, let a = p.actif, aDeux || a == config.camp, p.restant(a) < 10, p.cadence.secondes > 30 {
            avertiTemps = true
            Retours.commun.jouer(.temps)
        }
    }

    // MARK: Décisions du joueur

    func abandonner() {
        let perdant = aDeux ? partie.position.trait : config.camp
        terminer(FinDePartie(.victoire(perdant.adverse), .abandon))
    }
    func reclamerNulle() { if let r = nulleReclamable { terminer(FinDePartie(.nulle, r)) } }
    /// À deux, la nulle est immédiate ; contre un adversaire, il juge la position.
    func proposerNulle() {
        if aDeux { terminer(FinDePartie(.nulle, .accord)); return }
        guard auJoueur, !verifie else { return }
        message = nil; verifie = true
        let g = partie
        Task {
            let r = try? await Regie.commune.evaluer(g, limite: .noeuds(200_000))
            // `suspendre` a pu annuler la demande entre-temps.
            guard verifie, fin == nil, partie == g else { return }
            verifie = false
            let pourLui = r?.premiere?.evaluation.inverse
            if g.position.numeroCoup >= 30, let e = pourLui, e.mat == nil, e.centipions <= 20 { terminer(FinDePartie(.nulle, .accord)) }
            else { message = String(localized: "\(adversaire?.nom ?? "") refuse la nulle.") }
        }
    }
    func reprendre() {
        guard peutReprendre else { return }
        tache?.cancel(); tacheCoach?.cancel()
        reflechit = false; precoup = nil; vu = nil
        effacerIndice()
        partie.annuler()
        while !aDeux, partie.position.trait != config.camp, !partie.coups.isEmpty { partie.annuler() }
        if pendule != nil { pendule!.demarrer(partie.position.trait) }
        nommerOuverture()
        sauvegarder()
        if auJoueur { preparerCoach() } else { repondre() }
    }

    private func terminer(_ f: FinDePartie) {
        guard fin == nil else { return }
        tache?.cancel(); tacheCoach?.cancel(); battement?.cancel()
        reflechit = false; verifie = false; precoup = nil; alerte = nil
        pendule?.suspendre()
        fin = f
        Self.effacerSauvegarde()
        noterDuree()
        Task { await Regie.commune.stockfish.arreter() }
        Retours.commun.jouer(f.resultat == .nulle ? .nulle : aDeux || f.resultat.vainqueur == config.camp ? .victoire : .defaite)
        guard partie.coups.count >= 2 else { return }
        let p = PartieJouee(id: id, blancs: nom(.blanc), noirs: nom(.noir), camp: aDeux ? nil : config.camp, adversaire: adversaire?.id, niveauAdverse: adversaire?.niveau,
                            fen: config.fen, coups: partie.coups.map(\.uci).joined(separator: " "), resultat: f.resultat, raison: f.raison,
                            cadence: config.cadence?.texte ?? String(localized: "Sans limite"), categorie: (config.cadence?.categorie ?? .sansLimite).rawValue,
                            coach: config.coach, eco: ouverture?.eco, ouverture: ouverture?.nom)
        Magasin.commun.enregistrer(p)
        partieEnregistree = p
        if let a = adversaire, !assistee, config.fen == nil, let s = p.score { Profil.commun.partie(contre: a.niveau, score: s) }
        Badges.verifier()
    }

    private func nommerOuverture() {
        guard config.fen == nil, partie.coups.count <= 40, let b = Bases.ouvertures else { return }
        let g = partie
        Task { if let r = try? await b.reconnaitre(g), g.coups.count == partie.coups.count { ouverture = r.ouverture } }
    }

    // MARK: Coach

    private func preparerCoach() {
        guard config.coach, fin == nil else { return }
        let g = partie
        guard analysee != g.position.cle else { return }
        tacheCoach?.cancel()
        analyse = nil; analysee = nil
        tacheCoach = Task { [weak self] in
            guard let r = try? await Regie.commune.evaluer(g, limite: .noeuds(400_000)), !Task.isCancelled else { return nil }
            if let self, self.partie == g { self.analyse = r; self.analysee = g.position.cle }
            return r
        }
    }
    private func analyseCourante() async -> ResultatAnalyse? {
        if let analyse, analysee == partie.position.cle { return analyse }
        if tacheCoach == nil || tacheCoach!.isCancelled { preparerCoach() }
        if let r = await tacheCoach?.value { return r }
        return try? await Regie.commune.evaluer(partie, limite: .noeuds(200_000))
    }

    /// Le coup est montré, contrôlé, puis confirmé ou soumis à réflexion si c'est une gaffe.
    private func verifier(_ c: Coup) {
        verifie = true
        let g = partie, p = g.position
        Task {
            let avant = await analyseCourante()
            var h = g
            h.jouer(c)
            var texte: String?
            if let a = avant?.premiere, a.coups.first != c, h.finAutomatique == nil,
               let r = try? await Regie.commune.evaluer(h, limite: .noeuds(200_000)), let e = r.premiere {
                let perte = Classement.perte(avant: a.evaluation, apres: e.evaluation.inverse)
                if perte >= Classement.erreur {
                    let x = Explicateur.expliquer(CoupAnalyse(essai: c, dans: p, avant: a, apres: e, perte: perte))
                    texte = x.permet ?? String(localized: "Après \(Notation.san(c, dans: p, style: Reglages.commun.notation)), la suite \(Notation.suite(e.coups, depuis: h.position, style: Reglages.commun.notation, max: 3)) te pose problème.")
                }
            }
            // Partie quittée pendant le contrôle : le coup n'est pas joué.
            guard verifie, fin == nil, partie == g else { return }
            verifie = false
            if let texte {
                pendule?.suspendre()
                alerte = Alerte(coup: c, titre: String(localized: "Attends une seconde"), texte: texte)
            } else { appliquer(c); suite() }
        }
    }
    func confirmer(_ a: Alerte) {
        alerte = nil
        pendule?.demarrer(partie.position.trait)
        appliquer(a.coup); suite()
    }
    func reflechir() {
        alerte = nil
        pendule?.demarrer(partie.position.trait)
    }

    /// Demande l'indice suivant : idée, puis pièce, puis coup.
    func demanderIndice() {
        guard config.coach, auJoueur, !verifie else { return }
        let suivant = Explicateur.Palier(rawValue: (palier?.rawValue ?? 0) + 1) ?? .coup
        verifie = true
        let g = partie
        Task {
            let r = await analyseCourante()
            guard verifie, partie == g else { return }
            verifie = false
            guard let l = r?.premiere else { indice = String(localized: "Le coach n'a pas pu analyser cette position."); return }
            palier = suivant
            indice = Explicateur.indice(suivant, position: g.position, ligne: l.coups, evaluation: l.evaluation)
            flecheIndice = suivant == .coup ? l.coups.first : nil
        }
    }
    private func effacerIndice() { indice = nil; palier = nil; flecheIndice = nil; message = nil }

    // MARK: Sauvegarde

    private static var fichier: URL { URL.applicationSupportDirectory.appending(path: "partie-en-cours.json") }
    private func sauvegarder() {
        guard fin == nil, !partie.coups.isEmpty else { return }
        var p = pendule
        p?.suspendre()
        let s = Sauvegarde(id: id, config: config, partie: partie, pendule: p, date: .now, assistee: assistee)
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: Self.fichier, options: .atomic)
    }
    static func sauvegardee() -> Sauvegarde? {
        (try? Data(contentsOf: fichier)).flatMap { try? JSONDecoder().decode(Sauvegarde.self, from: $0) }
    }
    static func effacerSauvegarde() { try? FileManager.default.removeItem(at: fichier) }
}
