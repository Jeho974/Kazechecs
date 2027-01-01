import Coach
import Contenus
import Foundation
import Moteurs
import Observation
import os
import Progression
import ReglesEchecs
import SwiftData

/// Lancement par les tests d'interface : progression vierge, en mémoire.
enum Essais {
    static let actifs = ProcessInfo.processInfo.arguments.contains("-essais")
    static func preparer() {
        guard actifs, let b = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: b)
        SessionPartie.effacerSauvegarde()
    }
    /// Progression inventée pour les captures d'écran, en mémoire seulement.
    static let exemple = actifs && ProcessInfo.processInfo.arguments.contains("-exemple")
    static func remplir(_ m: Magasin) {
        let p = Profil.commun
        p.d.niveauOuvert = 4; p.d.jeu = Glicko2(classement: 1480, deviation: 70); p.d.puzzles = Glicko2(classement: 1530, deviation: 60)
        for l in Contenus.lecons.prefix(18) { m.terminer(lecon: l.id, score: 0.9) }
        let themes = ["fork", "pin", "mateIn2", "backRankMate", "skewer"]
        for i in 0..<60 { m.enregistrer(PuzzleFait(puzzle: "exemple\(i)", date: .now.addingTimeInterval(Double(i - 60) * 40_000), classement: 1400 + i * 3, reussi: i % 5 == 1 ? i % 3 == 0 : i % 7 != 0, themes: [themes[i % 5]], mode: "adaptatif", classementApres: 1380 + Double(i) * 2.5)) }
        // Parties simulées puis réellement analysées, fournies par les tests d'interface.
        if let u = ProcessInfo.processInfo.environment["EXEMPLE"], let d = try? Data(contentsOf: URL(fileURLWithPath: u)), let l = try? JSONDecoder().decode([PartieJouee].self, from: d) {
            for (i, var p) in l.enumerated() { p.date = .now.addingTimeInterval(Double(-i) * 90_000); m.ajouter([p]); Bilans.creerRevisions(p, dans: m) }
            return
        }
        for (i, g) in Contenus.celebres.prefix(6).enumerated() {
            m.ajouter([PartieJouee(id: "exemple\(i)", date: .now.addingTimeInterval(Double(-i) * 90_000), blancs: i % 2 == 0 ? "Toi" : "Maéva", noirs: i % 2 == 0 ? "Maéva" : "Toi", camp: i % 2 == 0 ? .blanc : .noir, adversaire: "maeva", niveauAdverse: 1200,
                                   coups: g.partie.coups.map(\.uci).joined(separator: " "), resultat: i % 3 == 0 ? .nulle : .blancs, raison: .abandon, cadence: "10 + 0", categorie: "rapide")])
        }
    }
}

/// Enregistrement SwiftData : un genre, une clé, et la valeur encodée en JSON.
@Model nonisolated final class Fiche {
    #Unique<Fiche>([\.genre, \.cle])
    #Index<Fiche>([\.genre], [\.genre, \.cle])
    var genre: String
    var cle: String
    var date: Date
    var donnees: Data
    init(genre: String, cle: String, date: Date, donnees: Data) {
        self.genre = genre; self.cle = cle; self.date = date; self.donnees = donnees
    }
}

nonisolated protocol Stockable: Codable, Identifiable, Sendable where ID == String {
    static var genre: String { get }
    var date: Date { get }
}

// MARK: Valeurs enregistrées

nonisolated struct PartieJouee: Stockable, Hashable {
    static let genre = "partie"
    enum Origine: String, Codable { case app, lichess, chesscom, pgn }
    var id = UUID().uuidString
    var date = Date.now
    var blancs: String
    var noirs: String
    /// Camp du joueur ; `nil` pour une partie à deux ou importée sans joueur reconnu.
    var camp: Couleur?
    var adversaire: String?
    var niveauAdverse: Int?
    var fen: String?
    var coups: String
    var resultat: Resultat
    var raison: RaisonFin?
    var cadence: String
    var categorie: String
    var coach = false
    var favori = false
    var eco: String?
    var ouverture: String?
    /// Nature de la partie au regard du classement ; absente des parties de la version 1.0.0.
    var nature: NaturePartie?
    /// Secondes passées sur chaque coup, si la partie était chronométrée.
    var temps: [Double]?
    /// Ce qui permet de reconnaître la partie si elle est importée de nouveau.
    var identite: IdentitePartie?
    var origine = Origine.app
    var bilan: BilanEnregistre?

    var partie: Partie {
        let d = fen.flatMap { try? Position(fen: $0) } ?? .initiale
        return Partie(depart: d, coupsUCI: coups.split(separator: " ").map(String.init)) ?? Partie(depart: d)
    }
    var nombreDeCoups: Int { (coups.split(separator: " ").count + 1) / 2 }
    /// 1 gagné, ½ nulle, 0 perdu, du point de vue du joueur.
    var score: Double? {
        guard let camp, resultat != .enCours else { return nil }
        return resultat == .nulle ? 0.5 : resultat.vainqueur == camp ? 1 : 0
    }
    var titre: String { "\(blancs) – \(noirs)" }
}

/// Bilan d'analyse, réduit à ce que les écrans affichent.
nonisolated struct BilanEnregistre: Codable, Hashable {
    struct Coup: Codable, Hashable, Identifiable {
        var id: Int { indice }
        var indice: Int
        var qualite: QualiteCoup
        var phase: PhaseJeu
        var perte: Double
        var avant: Evaluation
        var apres: Evaluation
        var meilleure: [String]
        var refutation: [String]
        var permet: String?
        var aVoir: String?
        var theme: String?
        var humainJoue: Double?
        var humainMeilleur: Double?
        var lignes: (meilleure: [ReglesEchecs.Coup], refutation: [ReglesEchecs.Coup]) {
            (meilleure.compactMap { .init(uci: $0) }, refutation.compactMap { .init(uci: $0) })
        }
    }
    var coups: [Coup]
    /// Évaluations de chaque position, du point de vue des Blancs.
    var evaluations: [Evaluation]
    var precisionBlancs: Double?
    var precisionNoirs: Double?
    var premierTrait: Couleur

    init(_ b: BilanPartie, depart: Position) {
        coups = b.coups.map {
            Coup(indice: $0.indice, qualite: $0.qualite, phase: $0.phase, perte: $0.perte, avant: $0.avant, apres: $0.apres,
                 meilleure: $0.meilleure.prefix(8).map(\.uci), refutation: $0.refutation.prefix(8).map(\.uci), permet: $0.explication?.permet,
                 aVoir: $0.explication?.aVoir, theme: $0.explication?.theme, humainJoue: $0.humainJoue, humainMeilleur: $0.humainMeilleur)
        }
        evaluations = b.evaluations; precisionBlancs = b.precisionBlancs; precisionNoirs = b.precisionNoirs; premierTrait = depart.trait
    }
    func couleur(_ c: Coup) -> Couleur { c.indice % 2 == 0 ? premierTrait : premierTrait.adverse }
    func precision(_ c: Couleur) -> Double? { c == .blanc ? precisionBlancs : precisionNoirs }
    func nombre(_ q: QualiteCoup, _ c: Couleur) -> Int { coups.count { $0.qualite == q && couleur($0) == c } }
    func momentsCles(_ c: Couleur?, max n: Int = 6) -> [Coup] {
        coups.filter { (c == nil || couleur($0) == c) && ($0.qualite.estFaute || $0.qualite == .brillant) }
            .sorted { $0.perte > $1.perte }.prefix(n).sorted { $0.indice < $1.indice }
    }
    func perteMoyenne(_ p: PhaseJeu, _ c: Couleur) -> Double? {
        let l = coups.filter { $0.phase == p && couleur($0) == c }
        return l.isEmpty ? nil : l.reduce(0) { $0 + $1.perte } / Double(l.count)
    }
}

nonisolated struct LeconFaite: Stockable, Hashable {
    static let genre = "lecon"
    var id: String
    var date = Date.now
    /// Part d'exercices réussis du premier coup.
    var score: Double
    var fois = 1
    /// Date de réussite du test de validation ; absente pour une leçon seulement suivie.
    var valide: Date?
}

nonisolated struct PuzzleFait: Stockable, Hashable {
    static let genre = "puzzle"
    var id = UUID().uuidString
    var puzzle: String
    var date = Date.now
    var classement: Int
    var reussi: Bool
    var themes: [String]
    var mode: String
    /// Classement du joueur après ce puzzle, dans les modes classés.
    var classementApres: Double?
}

nonisolated struct Revision: Stockable, Hashable {
    static let genre = "carte"
    enum Sujet: Codable, Hashable {
        /// Puzzle raté.
        case puzzle(String)
        /// Erreur commise dans une partie.
        case erreur(fen: String, solution: [String], theme: String?, partie: String)
        /// Ligne d'ouverture du répertoire.
        case ouverture(LigneRepertoire)
        /// Leçon validée, à entretenir par quelques questions.
        case lecon(String)
    }
    var id: String
    var sujet: Sujet
    var suivi: CarteRevision
    var date: Date { suivi.echeance }
    enum CodingKeys: String, CodingKey { case id, sujet, suivi }
}

nonisolated struct LigneRepertoire: Codable, Hashable {
    var nom: String
    var ouverture: String
    var camp: Couleur
    var coups: [String]
    var notes: [String: String]
}

nonisolated struct FinaleFaite: Stockable, Hashable {
    static let genre = "finale"
    var id: String
    var date = Date.now
    var reussites = 0
    var essais = 0
    /// Réussites d'affilée, sans aide ; absentes avant la version 1.3.0.
    var suite: Int?
    /// Trois réussites d'affilée sans aide.
    var estMaitrisee: Bool { (suite ?? 0) >= 3 }
}

nonisolated struct JourActif: Stockable, Hashable {
    static let genre = "jour"
    var id: String
    var date: Date
    var minutes: Double = 0
    var puzzles = 0
    var lecons = 0
    var parties = 0
}

extension Date {
    /// « 2026-12-31 », dans le fuseau de l'iPhone.
    nonisolated var jourISO: String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: self)
        return Self.jourISO(c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    nonisolated static func jourISO(_ a: Int, _ m: Int, _ j: Int) -> String { "\(a)-\(m < 10 ? "0" : "")\(m)-\(j < 10 ? "0" : "")\(j)" }
    /// Numéro de jour local, stable entre deux lancements.
    var numeroDeJour: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0)), to: Calendar.current.startOfDay(for: self)).day ?? 0
    }
}

/// Décodage réparti sur tous les cœurs : un gros historique ne retarde presque pas l'ouverture.
nonisolated enum LectureParallele {
    static func decoder<T: Decodable & Sendable>(_ l: [Data], _ t: T.Type) -> [T] {
        let lot = 64
        guard l.count > lot else { let d = JSONDecoder(); return l.compactMap { try? d.decode(T.self, from: $0) } }
        let n = (l.count + lot - 1) / lot, resultats = OSAllocatedUnfairLock(initialState: [[T]](repeating: [], count: n))
        DispatchQueue.concurrentPerform(iterations: n) { i in
            let d = JSONDecoder(), r = l[i * lot..<min(l.count, (i + 1) * lot)].compactMap { try? d.decode(T.self, from: $0) }
            resultats.withLock { $0[i] = r }
        }
        return resultats.withLock { $0.flatMap(\.self) }
    }
}

// MARK: Magasin

/// Toute la progression, en mémoire et dans SwiftData.
@Observable
final class Magasin {
    static let commun = ouvrir()
    private static func ouvrir() -> Magasin {
        let t = ContinuousClock.now, m = ouvrirBase()
        Lancement.progression = Lancement.secondes(depuis: t)
        return m
    }
    private static func ouvrirBase() -> Magasin {
        do {
            let m = Magasin(conteneur: try ModelContainer(for: Fiche.self, configurations: ModelConfiguration(isStoredInMemoryOnly: Essais.actifs)))
            if Essais.exemple { Essais.remplir(m) }
            return m
        } catch {
            // La base reste intacte sur le disque : l'app s'ouvre, le signale et n'y touche pas.
            let m = Magasin(conteneur: try! ModelContainer(for: Fiche.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)))
            m.inaccessible = true
            m.erreur = error.localizedDescription
            return m
        }
    }

    private let conteneur: ModelContainer
    @ObservationIgnored private var contexte: ModelContext
    private let profil: Profil
    /// Dossier de la copie faite avant chaque restauration.
    private let dossier: URL
    /// Écriture sur le disque, remplacée dans les tests pour simuler un échec.
    @ObservationIgnored var valider: (ModelContext) throws -> Void = { try $0.save() }
    /// La progression enregistrée n'a pas pu être ouverte : rien de nouveau n'est conservé.
    private(set) var inaccessible = false
    /// Éléments présents dans la base mais illisibles par cette version. Ils ne sont jamais effacés d'office.
    private(set) var illisibles = 0
    private(set) var parties: [PartieJouee] = []
    private(set) var lecons: [String: LeconFaite] = [:]
    private(set) var puzzles: [PuzzleFait] = []
    private(set) var cartes: [String: Revision] = [:]
    private(set) var finales: [String: FinaleFaite] = [:]
    private(set) var jours: [Int: JourActif] = [:]
    /// Dernière erreur d'enregistrement, affichée dans les réglages.
    private(set) var erreur: String?

    init(conteneur: ModelContainer, profil: Profil = .commun, dossier: URL = .applicationSupportDirectory.appending(path: "Secours")) {
        self.conteneur = conteneur; self.profil = profil; self.dossier = dossier
        contexte = ModelContext(conteneur)
        contexte.autosaveEnabled = false
        recharger()
    }
    private func recharger() {
        appliquerProfilEnAttente()
        illisibles = 0
        func lire<T: Stockable>(_ t: T.Type) -> [T] {
            let g = T.genre
            do {
                let l = try contexte.fetch(FetchDescriptor<Fiche>(predicate: #Predicate { $0.genre == g }))
                let lus = LectureParallele.decoder(l.map(\.donnees), T.self)
                illisibles += l.count - lus.count
                return lus
            } catch { erreur = error.localizedDescription; return [] }
        }
        parties = lire(PartieJouee.self).sorted { $0.date > $1.date }
        lecons = Dictionary(lire(LeconFaite.self).map { ($0.id, $0) }) { a, _ in a }
        puzzles = lire(PuzzleFait.self).sorted { $0.date < $1.date }
        cartes = Dictionary(lire(Revision.self).map { ($0.id, $0) }) { a, _ in a }
        finales = Dictionary(lire(FinaleFaite.self).map { ($0.id, $0) }) { a, _ in a }
        jours = Dictionary(lire(JourActif.self).map { (Int($0.id) ?? $0.date.numeroDeJour, $0) }) { a, _ in a }
    }

    private func fiche(_ genre: String, _ cle: String) throws -> Fiche? {
        var d = FetchDescriptor<Fiche>(predicate: #Predicate { $0.genre == genre && $0.cle == cle })
        d.fetchLimit = 1
        return try contexte.fetch(d).first
    }
    private func ecrire<T: Stockable>(_ l: [T]) {
        modifier {
            let e = JSONEncoder()
            for x in l {
                let j = try e.encode(x)
                if let f = try fiche(T.genre, x.id) { f.donnees = j; f.date = x.date } else { contexte.insert(Fiche(genre: T.genre, cle: x.id, date: x.date, donnees: j)) }
            }
        }
    }
    private func ecrire<T: Stockable>(_ x: T) { ecrire([x]) }
    private func effacer<T: Stockable>(_ x: T) {
        modifier { if let f = try fiche(T.genre, x.id) { contexte.delete(f) } }
    }
    private func modifier(_ f: () throws -> Void) {
        do { try f(); try valider(contexte); if !inaccessible { erreur = nil } } catch { self.erreur = error.localizedDescription }
    }

    // MARK: Écriture

    func enregistrer(_ p: PartieJouee) {
        if let i = parties.firstIndex(where: { $0.id == p.id }) { parties[i] = p }
        else {
            parties.insert(p, at: parties.firstIndex { $0.date < p.date } ?? parties.count)
            if p.origine == .app { noter { $0.parties += 1 } }
        }
        ecrire(p)
    }
    /// Parties importées, écrites en une seule fois.
    func ajouter(_ l: [PartieJouee]) {
        let connus = Set(parties.map(\.id)), n = l.filter { !connus.contains($0.id) }
        parties = (parties + n).sorted { $0.date > $1.date }
        ecrire(n)
    }
    /// De quoi reconnaître les parties déjà présentes pendant un import.
    var doublons: Doublons {
        var d = Doublons()
        for p in parties {
            if let i = p.identite { d.connaitre(i) } else {
                // Partie jouée dans l'app ou importée par la version 1.0.0, qui prenait l'adresse comme identifiant.
                var i = p.identite([:], jour: p.date.jourISO)
                i.officiel = p.origine == .app ? p.id : IdentitePartie.adresse(p.id)
                d.connaitre(i, ancienne: true)
            }
        }
        return d
    }
    func supprimer(_ p: PartieJouee) {
        parties.removeAll { $0.id == p.id }
        effacer(p)
    }
    func terminer(lecon id: String, score: Double) {
        var l = lecons[id] ?? LeconFaite(id: id, score: score, fois: 0)
        l.score = max(l.score, score); l.fois += 1; l.date = .now
        lecons[id] = l
        ecrire(l)
        noter { $0.lecons += 1 }
    }
    /// Résultat d'un test de validation ou d'une révision : la leçon revient de plus en plus tard si elle est sue.
    func valider(lecon id: String, justes: Int, sur total: Int) {
        guard total > 0 else { return }
        let part = Double(justes) / Double(total), cle = "lecon-\(id)"
        if part >= 0.6 {
            var l = lecons[id] ?? LeconFaite(id: id, score: part)
            if l.valide == nil { l.valide = .now; lecons[id] = l; ecrire(l) }
        }
        var c = cartes[cle] ?? Revision(id: cle, sujet: .lecon(id), suivi: CarteRevision())
        c.suivi = c.suivi.apres(part == 1 ? .facile : part >= 0.6 ? .hesitation : .oubli)
        enregistrer(c)
    }
    func enregistrer(_ p: PuzzleFait) {
        puzzles.append(p)
        ecrire(p)
        noter { $0.puzzles += 1 }
    }
    func enregistrer(_ c: Revision) { cartes[c.id] = c; ecrire(c) }
    func supprimer(_ c: Revision) { cartes[c.id] = nil; effacer(c) }
    func noter(finale id: String, reussie: Bool, aidee: Bool = false) {
        var f = finales[id] ?? FinaleFaite(id: id)
        // Une réussite aidée ne compte pas pour la maîtrise, sans la remettre en cause.
        f.suite = reussie ? (f.suite ?? 0) + (aidee ? 0 : 1) : 0
        f.essais += 1; f.reussites += reussie ? 1 : 0; f.date = .now
        finales[id] = f
        ecrire(f)
    }
    func noter(_ f: (inout JourActif) -> Void) {
        let n = Date.now.numeroDeJour
        var j = jours[n] ?? JourActif(id: String(n), date: .now)
        f(&j)
        jours[n] = j
        ecrire(j)
    }

    // MARK: Lecture

    func cartesDues(_ d: Date = .now) -> [Revision] { cartes.values.filter { $0.suivi.estDue(d) }.sorted { $0.date < $1.date } }
    var serie: Int { Serie.longueur(Set(jours.filter { $0.value.puzzles + $0.value.lecons + $0.value.parties > 0 }.keys), aujourdhui: Date.now.numeroDeJour) }
    var bilansThemes: [BilanTheme] {
        var t: [String: (Int, Int)] = [:]
        // Seuls les derniers puzzles comptent : les faiblesses évoluent.
        for p in puzzles.suffix(300) { for h in p.themes { t[h, default: (0, 0)].0 += p.reussi ? 1 : 0; t[h]!.1 += p.reussi ? 0 : 1 } }
        return t.map { BilanTheme(theme: $0.key, reussis: $0.value.0, rates: $0.value.1) }
    }

    // MARK: Sauvegarde

    func sauvegarde() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return try e.encode(Sauvegarde(profil: profil.d, parties: parties, lecons: Array(lecons.values), puzzles: puzzles, cartes: Array(cartes.values),
                                       finales: Array(finales.values), jours: Array(jours.values)))
    }

    private var fichierSecours: URL { dossier.appending(path: "avant-restauration.json") }
    /// Date de la copie faite avant la dernière restauration, si elle existe.
    var dateSecours: Date? { (try? FileManager.default.attributesOfItem(atPath: fichierSecours.path))?[.modificationDate] as? Date }

    /// Remplace toute la progression par une sauvegarde déjà contrôlée. En cas d'échec, l'ancienne est intacte.
    func restaurer(_ s: Sauvegarde) throws {
        guard !inaccessible else { throw Sauvegarde.Erreur.baseInaccessible }
        let ancienne = Sauvegarde(profil: profil.d, parties: parties, lecons: Array(lecons.values), puzzles: puzzles, cartes: Array(cartes.values), finales: Array(finales.values), jours: Array(jours.values))
        do {
            try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
            try sauvegarde().write(to: fichierSecours, options: .atomic)
        } catch { throw Sauvegarde.Erreur.copieImpossible }
        try remplacer(par: s)
        // Tout vient d'être relu : ce qui est enregistré est bien ce qui était demandé.
        guard parties.count == s.parties.count, lecons.count == s.lecons.count, puzzles.count == s.puzzles.count, cartes.count == s.cartes.count,
              finales.count == s.finales.count, jours.count == s.jours.count, profil.d == s.profil else {
            try remplacer(par: ancienne)
            throw Sauvegarde.Erreur.verification
        }
    }
    /// Revient à la progression d'avant la dernière restauration.
    func annulerRestauration() throws { try restaurer(Sauvegarde.controler(Data(contentsOf: fichierSecours)).sauvegarde) }

    func toutEffacer() throws {
        guard !inaccessible else { throw Sauvegarde.Erreur.baseInaccessible }
        try remplacer(par: Sauvegarde(profil: .init(), parties: [], lecons: [], puzzles: [], cartes: [], finales: [], jours: []), illisibles: true)
        if FileManager.default.fileExists(atPath: fichierSecours.path) { try FileManager.default.removeItem(at: fichierSecours) }
        SessionPartie.effacerSauvegarde()
        HistoriqueCoach.effacer()
    }

    private struct Cle: Hashable { var genre: String, cle: String }
    private static let profilEnAttente = "profil-en-attente"

    /// Ajouts, modifications, suppressions et profil partent dans une seule transaction : tout passe, ou rien ne change.
    /// Les éléments illisibles par cette version restent en place, sauf demande contraire.
    private func remplacer(par s: Sauvegarde, illisibles tout: Bool = false) throws {
        let e = JSONEncoder()
        var nouvelles: [Cle: (date: Date, donnees: Data)] = [:]
        func preparer<T: Stockable>(_ l: [T]) throws { for x in l { nouvelles[Cle(genre: T.genre, cle: x.id)] = (x.date, try e.encode(x)) } }
        try preparer(s.parties); try preparer(s.lecons); try preparer(s.puzzles); try preparer(s.cartes); try preparer(s.finales); try preparer(s.jours)
        nouvelles[Cle(genre: Self.profilEnAttente, cle: "")] = (.now, try e.encode(s.profil))
        let connues = Set(parties.map { Cle(genre: PartieJouee.genre, cle: $0.id) } + lecons.values.map { Cle(genre: LeconFaite.genre, cle: $0.id) } + puzzles.map { Cle(genre: PuzzleFait.genre, cle: $0.id) }
            + cartes.values.map { Cle(genre: Revision.genre, cle: $0.id) } + finales.values.map { Cle(genre: FinaleFaite.genre, cle: $0.id) } + jours.values.map { Cle(genre: JourActif.genre, cle: $0.id) })
        // Contexte réservé à l'opération : en cas d'échec, il disparaît avec toutes ses modifications.
        let c = ModelContext(conteneur)
        c.autosaveEnabled = false
        do {
            for f in try c.fetch(FetchDescriptor<Fiche>()) {
                let k = Cle(genre: f.genre, cle: f.cle)
                if let n = nouvelles.removeValue(forKey: k) { f.date = n.date; f.donnees = n.donnees } else if tout || connues.contains(k) { c.delete(f) }
            }
            for (k, n) in nouvelles { c.insert(Fiche(genre: k.genre, cle: k.cle, date: n.date, donnees: n.donnees)) }
            try valider(c)
        } catch { throw Sauvegarde.Erreur.ecriture(error.localizedDescription) }
        contexte = ModelContext(conteneur)
        contexte.autosaveEnabled = false
        erreur = nil
        recharger()
    }
    /// Le profil vit hors de la base : il y attend d'être appliqué, même si l'app a été fermée juste après la transaction.
    private func appliquerProfilEnAttente() {
        guard let f = try? fiche(Self.profilEnAttente, "") else { return }
        if let p = try? JSONDecoder().decode(Profil.Donnees.self, from: f.donnees) { profil.d = p }
        contexte.delete(f)
        do { try contexte.save() } catch { contexte.rollback() }
    }
}
