import Coach
import Contenus
import Foundation
import Observation
import Progression
import ReglesEchecs

nonisolated enum ModePuzzles: Hashable {
    case adaptatif, theme(String), course(Int), survie, jour, revision
    var cle: String {
        switch self {
        case .adaptatif: "adaptatif"
        case .theme: "theme"
        case .course: "course"
        case .survie: "survie"
        case .jour: "jour"
        case .revision: "revision"
        }
    }
    /// Modes qui font évoluer le classement.
    var classe: Bool { switch self { case .adaptatif, .theme, .jour: true; default: false } }
}

/// Enchaînement de puzzles dans un mode donné.
@Observable
final class SessionPuzzles {
    enum Etat: Equatable { case chargement, resolution, reussi, rate, vide, termine }

    let mode: ModePuzzles
    /// Nombre de puzzles à faire, pour une séance ; `nil` sans limite.
    let objectif: Int?
    private(set) var etat = Etat.chargement
    private(set) var position: Position = .initiale
    private(set) var camp = Couleur.blanc
    private(set) var dernier: Coup?
    private(set) var marque: (Case, Marque)?
    private(set) var fleche: Coup?
    private(set) var puzzle: Puzzle?
    private(set) var themes: [String] = []
    private(set) var reussis = 0
    private(set) var rates = 0
    private(set) var variation: Int?
    private(set) var explication: String?
    private(set) var indiceUtilise = false
    private(set) var pieceIndice: Case?
    /// Fin de la course.
    private(set) var echeance: Date?
    private(set) var record = false

    private var solution: [Coup] = []
    private var rang = 0
    private var carte: Revision?
    private var vus: Set<String> = []
    private var faute = false
    private var bloque = false
    private var tache: Task<Void, Never>?
    private var file: [Revision] = []

    init(_ m: ModePuzzles, objectif: Int? = nil) {
        mode = m; self.objectif = objectif
        vus = Set(Magasin.commun.puzzles.suffix(3000).map(\.puzzle))
        if m == .revision { file = Magasin.commun.cartesDues().filter { if case .ouverture = $0.sujet { false } else { true } } }
    }

    var camps: Set<Couleur> { etat == .resolution && !bloque && position.trait == camp ? [camp] : [] }
    var total: Int { reussis + rates }
    var restantes: Int { file.count }
    var chrono: Bool { if case .course = mode { true } else { false } }
    var enchaine: Bool { switch mode { case .course, .survie: true; default: false } }
    var peutMontrer: Bool { etat == .resolution && !enchaine }

    func demarrer() {
        guard puzzle == nil, carte == nil, etat == .chargement else { return }
        if case .course(let m) = mode {
            echeance = .now + TimeInterval(m * 60)
            tache = Task { [weak self] in
                try? await Task.sleep(for: .seconds(m * 60))
                if !Task.isCancelled { self?.terminer() }
            }
        }
        suivant()
    }
    func arreter() { tache?.cancel() }

    /// Difficulté visée : la course et la survie montent progressivement.
    private var visee: Int {
        let c = Int(Profil.commun.d.puzzles.classement)
        return switch mode {
        case .course: max(500, c - 400) + reussis * 35
        case .survie: max(500, c - 500) + reussis * 45
        default: c
        }
    }

    func suivant() {
        if etat == .termine { return }
        if let objectif, total >= objectif { terminer(); return }
        etat = .chargement; marque = nil; fleche = nil; explication = nil; variation = nil; indiceUtilise = false; pieceIndice = nil
        faute = false; bloque = false; carte = nil; themes = []
        if mode == .revision { suivanteRevision(); return }
        let cible = visee, exclus = vus, m = mode
        Task {
            guard let b = Bases.puzzles else { etat = .vide; return }
            var p: Puzzle?
            switch m {
            case .jour: p = try? await b.duJour(Date.now.numeroDeJour)
            case .theme(let t): p = try? await b.tirer(autour: cible, theme: t, exclus: exclus)
            default: p = try? await b.tirer(autour: cible, exclus: exclus)
            }
            guard let p, etat != .termine else { if etat != .termine { etat = .vide }; return }
            themes = ((try? await b.themes(de: p)) ?? []).filter { ThemesPuzzles.noms[$0] != nil }
            presenter(p)
        }
    }
    private func suivanteRevision() {
        guard !file.isEmpty else { if total == 0 { etat = .vide } else { terminer() }; return }
        let c = file.removeFirst()
        carte = c
        switch c.sujet {
        case .puzzle(let id):
            Task {
                guard let b = Bases.puzzles, let p = try? await b.puzzle(id: id) else { Magasin.commun.supprimer(c); suivanteRevision(); return }
                themes = ((try? await b.themes(de: p)) ?? []).filter { ThemesPuzzles.noms[$0] != nil }
                presenter(p)
            }
        case .erreur(let fen, let s, let t, _):
            guard let p = try? Position(fen: fen) else { Magasin.commun.supprimer(c); suivanteRevision(); return }
            puzzle = nil
            themes = t.flatMap { ThemesPuzzles.depuisMotif[$0] }.map { [$0] } ?? []
            position = p; camp = p.trait; dernier = nil; solution = s.compactMap { Coup(uci: $0) }; rang = 0
            etat = .resolution
        case .ouverture: suivanteRevision()
        }
    }
    private func presenter(_ p: Puzzle) {
        puzzle = p; vus.insert(p.id)
        position = p.avant; camp = p.camp; dernier = nil; solution = p.solution; rang = 0
        etat = .resolution; bloque = true
        Task {
            try? await Task.sleep(for: .milliseconds(Essais.actifs ? 50 : 450))
            guard puzzle?.id == p.id, etat == .resolution else { return }
            jouerSur(p.coups[0]); bloque = false
        }
    }
    private func jouerSur(_ c: Coup) {
        Retours.commun.jouer(c, dans: position)
        position = position.apres(c); dernier = c
    }

    func jouer(_ c: Coup) {
        guard etat == .resolution, !bloque, rang < solution.count, position.estLegal(c) else { return }
        pieceIndice = nil
        // Un mat différent de la solution est accepté : le but est atteint.
        let juste = c == solution[rang] || position.apres(c).estMat
        guard juste else { echouer(c); return }
        jouerSur(c)
        rang = position.estMat ? solution.count : rang + 1
        if rang >= solution.count { reussir(); return }
        bloque = true
        let r = solution[rang]
        Task {
            try? await Task.sleep(for: .milliseconds(Essais.actifs ? 50 : 350))
            guard etat == .resolution else { return }
            jouerSur(r); rang += 1; bloque = false
        }
    }
    private func reussir() {
        marque = dernier.map { ($0.arrivee, .juste) }
        etat = faute ? .rate : .reussi
        if !faute { reussis += 1; Retours.commun.jouer(.juste); noter(true) }
        if enchaine { avancer() }
    }
    private func echouer(_ c: Coup) {
        Retours.commun.jouer(.faux)
        marque = (c.arrivee, .faux)
        if !faute { faute = true; rates += 1; noter(false) }
        if enchaine {
            etat = .rate
            if mode == .survie { terminer(apres: 1.2) } else { avancer(0.7) }
            return
        }
        // La position est rendue : on peut chercher encore, sans effet sur le résultat.
        explication = String(localized: "\(Notation.san(c, dans: position, style: Reglages.commun.notation)) ne marche pas. Cherche encore ou regarde la solution.")
    }
    private func avancer(_ s: Double = 0.35) {
        Task { try? await Task.sleep(for: .seconds(s)); if etat != .termine { suivant() } }
    }

    func demanderIndice() {
        guard etat == .resolution, !bloque, rang < solution.count else { return }
        if pieceIndice == nil { pieceIndice = solution[rang].depart; indiceUtilise = true } else { fleche = solution[rang] }
    }
    /// Déroule la solution à l'écran.
    func montrer() {
        guard etat == .resolution, !bloque else { return }
        if !faute { faute = true; rates += 1; noter(false) }
        bloque = true; pieceIndice = nil; marque = nil; explication = nil
        Task {
            while rang < solution.count {
                fleche = solution[rang]
                try? await Task.sleep(for: .milliseconds(650))
                fleche = nil
                jouerSur(solution[rang]); rang += 1
                try? await Task.sleep(for: .milliseconds(450))
            }
            marque = dernier.map { ($0.arrivee, .juste) }
            etat = .rate
        }
    }

    private func noter(_ ok: Bool) {
        let avant = Profil.commun.d.puzzles.classement
        if let p = puzzle {
            // Un indice ne pénalise pas, mais la réussite aidée ne fait pas monter le classement.
            if mode.classe, !(ok && indiceUtilise) { Profil.commun.puzzle(classement: p.classement, reussi: ok); variation = Int(Profil.commun.d.puzzles.classement.rounded()) - Int(avant.rounded()) }
            Magasin.commun.enregistrer(PuzzleFait(puzzle: p.id, classement: p.classement, reussi: ok, themes: themes, mode: mode.cle, classementApres: mode.classe ? Profil.commun.d.puzzles.classement : nil))
            if !ok, Magasin.commun.cartes["puzzle-\(p.id)"] == nil { Magasin.commun.enregistrer(Revision(id: "puzzle-\(p.id)", sujet: .puzzle(p.id), suivi: CarteRevision(echeance: .now + 86400))) }
            if mode == .jour { Profil.commun.d.dernierPuzzleDuJour = Date.now.numeroDeJour }
        } else { Magasin.commun.noter { $0.puzzles += 1 } }
        if var c = carte { c.suivi = c.suivi.apres(ok ? (indiceUtilise ? .hesitation : .facile) : .oubli); Magasin.commun.enregistrer(c) }
        Badges.verifier()
    }
    func terminer() {
        guard etat != .termine else { return }
        tache?.cancel()
        etat = .termine
        switch mode {
        case .course: if reussis > Profil.commun.d.recordCourse { Profil.commun.d.recordCourse = reussis; record = true }
        case .survie: if reussis > Profil.commun.d.recordSurvie { Profil.commun.d.recordSurvie = reussis; record = true }
        default: break
        }
        if record { Retours.commun.jouer(.victoire) }
        Badges.verifier()
    }
    private func terminer(apres s: Double) { Task { try? await Task.sleep(for: .seconds(s)); terminer() } }
}
