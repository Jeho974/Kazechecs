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
        var incident: Bool?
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
    /// Menaces affichées à la demande, pour la position courante seulement.
    private(set) var menaces: [Menace]?
    private var analyse: ResultatAnalyse?
    private var analysee: Position.Cle?
    /// Une aide a été utilisée : la partie ne compte pas dans le classement.
    private(set) var assistee = false
    /// Un moteur a échoué pendant la partie.
    private(set) var incident = false
    /// La sauvegarde automatique n'a pas pu être écrite.
    private(set) var sauvegardeEnEchec = false
    private(set) var partieEnregistree: PartieJouee?
    private(set) var message: String?

    private var tache: Task<Void, Never>?
    private var tacheCoach: Task<ResultatAnalyse?, Never>?
    private var battement: Task<Void, Never>?
    /// Change à chaque contrôle lancé ou abandonné : une réponse tardive ne concerne plus la partie.
    private var controle = 0
    private var avertiTemps = false
    private var debutActivite = Date.now
    /// Horloge monotone, remplacée dans les tests.
    @ObservationIgnored var horloge: () -> Double = { Pendule.maintenant }

    init(_ c: Config) {
        id = UUID().uuidString; config = c
        adversaire = Self.adversaire(c)
        partie = Partie(depart: c.depart)
        pendule = c.cadence.map(Pendule.init)
        assistee = c.coach
    }
    init(_ s: Sauvegarde) {
        id = s.id; config = s.config; partie = s.partie; pendule = s.pendule; assistee = s.assistee; incident = s.incident ?? false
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
    var nature: NaturePartie { .init(aDeux: aDeux, coach: config.coach, assistee: assistee, positionChoisie: config.fen != nil, erreurTechnique: incident) }
    var nulleReclamable: RaisonFin? { auJoueur ? partie.nulleReclamable : nil }
    var peutReprendre: Bool { config.coach && fin == nil && !verifie && partie.coups.count >= (aDeux ? 1 : config.camp == partie.depart.trait ? 1 : 2) }

    // MARK: Déroulement

    /// (Re)lance la pendule et l'adversaire : au début, à la reprise ou au retour au premier plan.
    func activer() {
        guard fin == nil else { return }
        debutActivite = .now
        if partie.coups.isEmpty { Retours.commun.jouer(.debut) }
        // La pendule part au premier coup, sauf reprise.
        if pendule != nil, !partie.coups.isEmpty, alerte == nil, !verifie { pendule!.demarrer(partie.position.trait, a: horloge()) }
        lancerBattement()
        if !auJoueur { repondre() } else { preparerCoach() }
        nommerOuverture()
    }
    func suspendre() {
        tache?.cancel(); tacheCoach?.cancel(); battement?.cancel()
        reflechit = false; arreterControle()
        pendule?.suspendre(a: horloge())
        noterDuree()
        sauvegarder()
    }
    private func noterDuree() {
        let m = min(180, Date.now.timeIntervalSince(debutActivite) / 60)
        if m > 0.1 { Magasin.commun.noter { $0.minutes += m } }
        debutActivite = .now
    }

    func jouer(_ c: Coup) {
        // Un seul instant pour juger le temps et mettre la pendule à jour.
        let t = horloge()
        guard auJoueur, enDirect, !verifie, alerte == nil, partie.position.estLegal(c), !tempsEcoule(a: t) else { return }
        effacerIndice()
        if config.coach { verifier(c, a: t) } else { appliquer(c, a: t); suite() }
    }
    private func appliquer(_ c: Coup, a t: Double) {
        let p = partie.position
        guard fin == nil, !tempsEcoule(a: t), p.estLegal(c) else { return }
        if pendule != nil { pendule!.coupJoue(par: p.trait, a: t) }
        partie.jouer(c)
        Retours.commun.jouer(c, dans: p)
        nommerOuverture()
        sauvegarder()
    }
    /// Termine la partie si le camp au trait n'a plus de temps à cet instant.
    private func tempsEcoule(a t: Double) -> Bool {
        guard fin == nil, let c = pendule?.tombee(a: t) else { return false }
        pendule!.suspendre(a: t)
        let gagne = partie.position.peutMater(c.adverse)
        terminer(FinDePartie(gagne ? .victoire(c.adverse) : .nulle, gagne ? .temps : .tempsSansMateriel))
        return true
    }
    private func suite() {
        guard fin == nil else { return }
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
        let restant = pendule.map { Duration.seconds($0.restant(camp, a: horloge())) }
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
                self.appliquer(d.coup, a: self.horloge())
                self.suite()
            } catch is CancellationError {
            } catch {
                guard let self, self.partie == g else { return }
                self.reflechit = false
                self.erreur = error.localizedDescription
                self.incident = true
                self.pendule?.suspendre(a: self.horloge())
            }
        }
    }
    /// Montre ou masque ce que l'adversaire menace. Réservé aux parties avec coach.
    func montrerMenaces() {
        guard config.coach, auJoueur, enDirect, alerte == nil else { return }
        if menaces != nil { menaces = nil; return }
        effacerIndice()
        menaces = Menace.contre(partie.position.trait, dans: partie.position)
        message = menaces == nil ? String(localized: "Tu es en échec : réponds d'abord à cette menace.") : menaces!.isEmpty ? String(localized: "Aucune menace immédiate : ni mat en un coup, ni pièce à prendre.") : nil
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
        let t = horloge()
        guard !tempsEcoule(a: t), let p = pendule else { return }
        if !avertiTemps, let a = p.actif, aDeux || a == config.camp, p.restant(a, a: t) < 10, p.cadence.secondes > 30 {
            avertiTemps = true
            Retours.commun.jouer(.temps)
        }
    }

    // MARK: Décisions du joueur

    func abandonner() {
        guard !tempsEcoule(a: horloge()) else { return }
        let perdant = aDeux ? partie.position.trait : config.camp
        terminer(FinDePartie(.victoire(perdant.adverse), .abandon))
    }
    func reclamerNulle() { if let r = nulleReclamable, !tempsEcoule(a: horloge()) { terminer(FinDePartie(.nulle, r)) } }
    /// À deux, la nulle est immédiate ; contre un adversaire, il juge la position.
    func proposerNulle() {
        if aDeux { terminer(FinDePartie(.nulle, .accord)); return }
        guard auJoueur, !verifie else { return }
        guard let n = lancerControle() else { return }
        message = nil
        let g = partie
        Task {
            let r = try? await Regie.commune.evaluer(g, limite: .noeuds(200_000))
            guard finirControle(n, g) else { return }
            relancerPendule()
            let pourLui = r?.premiere?.evaluation.inverse
            if g.position.numeroCoup >= 30, let e = pourLui, e.mat == nil, e.centipions <= 20 { terminer(FinDePartie(.nulle, .accord)) }
            else { message = String(localized: "\(adversaire?.nom ?? "") refuse la nulle.") }
        }
    }
    func reprendre() {
        guard peutReprendre, !tempsEcoule(a: horloge()) else { return }
        tache?.cancel(); tacheCoach?.cancel()
        reflechit = false; precoup = nil; vu = nil
        effacerIndice()
        let avant = partie.coups.count
        partie.annuler()
        while !aDeux, partie.position.trait != config.camp, !partie.coups.isEmpty { partie.annuler() }
        pendule?.annuler(avant - partie.coups.count, a: horloge())
        // De retour au début, la pendule attend de nouveau le premier coup.
        if partie.coups.isEmpty { pendule = config.cadence.map(Pendule.init) } else { relancerPendule() }
        ouverture = nil
        nommerOuverture()
        sauvegarder()
        if auJoueur { preparerCoach() } else { repondre() }
    }

    private func terminer(_ f: FinDePartie) {
        guard fin == nil else { return }
        tache?.cancel(); tacheCoach?.cancel(); battement?.cancel()
        reflechit = false; arreterControle(); precoup = nil; alerte = nil
        pendule?.suspendre(a: horloge())
        fin = f
        effacerMaSauvegarde()
        noterDuree()
        Task { await Regie.commune.stockfish.arreter() }
        Retours.commun.jouer(f.resultat == .nulle ? .nulle : aDeux || f.resultat.vainqueur == config.camp ? .victoire : .defaite)
        guard partie.coups.count >= 2 else { return }
        let p = PartieJouee(id: id, blancs: nom(.blanc), noirs: nom(.noir), camp: aDeux ? nil : config.camp, adversaire: adversaire?.id, niveauAdverse: adversaire?.niveau,
                            fen: config.fen, coups: partie.coups.map(\.uci).joined(separator: " "), resultat: f.resultat, raison: f.raison,
                            cadence: config.cadence?.texte ?? String(localized: "Sans limite"), categorie: (config.cadence?.categorie ?? .sansLimite).rawValue,
                            coach: config.coach, eco: ouverture?.eco, ouverture: ouverture?.nom, nature: nature, temps: tempsParCoup)
        Magasin.commun.enregistrer(p)
        partieEnregistree = p
        if nature.compte, let a = adversaire, let s = p.score { Profil.commun.partie(contre: a.niveau, score: s) }
        Badges.verifier()
    }

    private func nommerOuverture() {
        guard config.fen == nil, partie.coups.count <= 40, let b = Bases.ouvertures else { return }
        let g = partie
        Task { if let r = try? await b.reconnaitre(g), g == partie { ouverture = r.ouverture } }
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

    /// Commence une réflexion du coach : la pendule s'arrête, le joueur ne paie pas le calcul.
    private func lancerControle(a t: Double? = nil) -> Int? {
        let t = t ?? horloge()
        guard !verifie, !tempsEcoule(a: t) else { return nil }
        verifie = true; controle += 1
        pendule?.suspendre(a: t)
        return controle
    }
    /// La réponse concerne-t-elle toujours cette position ?
    private func finirControle(_ n: Int, _ g: Partie) -> Bool {
        guard verifie, controle == n, fin == nil, partie == g else { return false }
        verifie = false
        return true
    }
    private func arreterControle() { verifie = false; controle += 1 }
    /// La pendule ne tourne qu'après le premier coup.
    private func relancerPendule() { if !partie.coups.isEmpty { pendule?.demarrer(partie.position.trait, a: horloge()) } }

    /// Le coup est montré, contrôlé, puis confirmé ou soumis à réflexion si c'est une gaffe.
    private func verifier(_ c: Coup, a t: Double) {
        guard let n = lancerControle(a: t) else { return }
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
            guard finirControle(n, g) else { return }
            if let texte {
                // Lire l'explication ne coûte pas de temps non plus.
                alerte = Alerte(coup: c, titre: String(localized: "Attends une seconde"), texte: texte)
            } else { appliquer(c, a: horloge()); suite() }
        }
    }
    func confirmer(_ a: Alerte) {
        alerte = nil
        appliquer(a.coup, a: horloge()); suite()
    }
    func reflechir() {
        alerte = nil
        relancerPendule()
    }

    /// Demande l'indice suivant : idée, puis pièce, puis coup.
    func demanderIndice() {
        guard config.coach, auJoueur, !verifie, let n = lancerControle() else { return }
        let suivant = Explicateur.Palier(rawValue: (palier?.rawValue ?? 0) + 1) ?? .coup
        let g = partie
        Task {
            let r = await analyseCourante()
            guard finirControle(n, g) else { return }
            relancerPendule()
            guard let l = r?.premiere else { indice = String(localized: "Le coach n'a pas pu analyser cette position."); return }
            palier = suivant
            indice = Explicateur.indice(suivant, position: g.position, ligne: l.coups, evaluation: l.evaluation)
            flecheIndice = suivant == .coup ? l.coups.first : nil
        }
    }
    private func effacerIndice() { indice = nil; palier = nil; flecheIndice = nil; message = nil; menaces = nil }

    // MARK: Sauvegarde

    private static var fichier: URL { URL.applicationSupportDirectory.appending(path: "partie-en-cours.json") }
    /// Le fichier reflète exactement la partie : tous les coups repris, il n'y a plus rien à reprendre.
    private func sauvegarder() {
        guard fin == nil else { return }
        guard !partie.coups.isEmpty else { effacerMaSauvegarde(); return }
        var p = pendule
        p?.suspendre(a: horloge())
        let s = Sauvegarde(id: id, config: config, partie: partie, pendule: p, date: .now, assistee: assistee, incident: incident)
        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try JSONEncoder().encode(s).write(to: Self.fichier, options: .atomic)
            sauvegardeEnEchec = false
        } catch { sauvegardeEnEchec = true }
    }
    /// N'efface jamais la sauvegarde d'une autre partie.
    private func effacerMaSauvegarde() { if Self.sauvegardee()?.id == id { Self.effacerSauvegarde() } }
    /// Secondes passées sur chaque coup, si la partie était chronométrée.
    private var tempsParCoup: [Double]? {
        guard let p = pendule, p.historique.count == partie.coups.count else { return nil }
        var dernier = [Double(p.cadence.secondes), Double(p.cadence.secondes)], l: [Double] = []
        for (i, h) in p.historique.enumerated() {
            let c = Int((i % 2 == 0 ? partie.depart.trait : partie.depart.trait.adverse).rawValue)
            l.append(((dernier[c] - h[c]) * 10).rounded() / 10)
            dernier[c] = h[c] + Double(p.cadence.increment)
        }
        return l
    }
    static func sauvegardee() -> Sauvegarde? {
        (try? Data(contentsOf: fichier)).flatMap { try? JSONDecoder().decode(Sauvegarde.self, from: $0) }
    }
    static func effacerSauvegarde() { try? FileManager.default.removeItem(at: fichier) }
}
