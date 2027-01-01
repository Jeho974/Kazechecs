import Coach
import Contenus
import Foundation
import Moteurs
import Observation
import Progression
import ReglesEchecs

/// Point de départ d'une conversation : une position, ou une faute d'une partie analysée.
nonisolated struct CibleCoach: Hashable {
    var fen: String?
    var camp: Couleur?
    var partie: String?
    var indice: Int?
}

/// Questions gardées sur l'iPhone, seulement si le joueur le demande. Elles ne font pas partie de la sauvegarde exportée.
enum HistoriqueCoach {
    struct Echange: Codable, Identifiable { var id = UUID(); var date = Date.now; var question: String; var reponse: ReponseConversation }
    static let maximum = 50
    static var fichier = URL.applicationSupportDirectory.appending(path: "conversation.json")
    static var actif: Bool {
        get { UserDefaults.standard.bool(forKey: "historiqueCoach") }
        set { UserDefaults.standard.set(newValue, forKey: "historiqueCoach"); if !newValue { effacer() } }
    }
    static func lire() -> [Echange] { actif ? (try? JSONDecoder().decode([Echange].self, from: Data(contentsOf: fichier))) ?? [] : [] }
    static func ajouter(_ q: String, _ r: ReponseConversation) {
        guard actif else { return }
        try? FileManager.default.createDirectory(at: fichier.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(Array((lire() + [Echange(question: q, reponse: r)]).suffix(maximum))).write(to: fichier, options: [.atomic, .completeFileProtection])
    }
    static func effacer() { try? FileManager.default.removeItem(at: fichier) }
}

/// Conversation avec le coach. Aucun texte ne quitte l'iPhone.
@Observable
final class SessionCoach {
    struct Message: Identifiable {
        let id = UUID()
        var question: String
        var reponse: ReponseConversation?
        /// Même contenu, dit autrement par le modèle d'Apple ; affiché seulement s'il n'ajoute rien.
        var reformule: String?
        var developpe = false
    }
    private(set) var messages: [Message] = []
    private(set) var enCours = false
    private(set) var depart: Position
    let camp: Couleur?
    private let faute: FauteJoueur?
    /// Réponse montrée sur l'échiquier, et avancée dans sa variante.
    private(set) var montre: ReponseConversation?
    private(set) var rang = 0
    private var tache: Task<Void, Never>?

    init(_ c: CibleCoach) {
        faute = c.partie.flatMap { p in c.indice.flatMap { SuiviJoueur.commun.fautes[FauteJoueur.id(p, $0)] } }
        depart = faute?.position ?? c.fen.flatMap { try? Position(fen: $0) } ?? .initiale
        camp = c.camp ?? faute?.position.trait
    }

    var position: Position { montre.map { $0.variante.prefix(rang).reduce($0.depart) { $0.apres($1) } } ?? depart }
    var dernier: Coup? { montre.flatMap { rang > 0 ? $0.variante[rang - 1] : nil } }
    var longueur: Int { montre?.variante.count ?? 0 }
    /// Le coach a quitté la position étudiée pour montrer sa réponse.
    var estAilleurs: Bool { montre != nil && (rang > 0 || montre?.depart != depart) }

    var contexte: ContexteConversation {
        ContexteConversation(position: depart, camp: camp, niveau: .courant, style: Reglages.commun.notation, faute: faute?.position == depart ? faute?.analyse : nil, erreurs: faute?.reconnues ?? [],
                             profil: .actuel, glossaire: Dictionary(Contenus.glossaire.map { ($0.terme, $0.definition) }) { a, _ in a })
    }
    var suggestions: [String] {
        let deja = Set(messages.map(\.question))
        return ((messages.last?.reponse?.suites ?? []) + Conversation.suggestions(contexte)).reduce(into: []) { l, q in if !deja.contains(q), !l.contains(q) { l.append(q) } }
    }

    func demander(_ q: String) {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !enCours else { return }
        let x = contexte, d = Comprehension.lire(q, dans: x.position, termes: Array(x.glossaire.keys))
        messages.append(Message(question: q)); enCours = true; montre = nil; rang = 0
        let id = messages.last!.id
        tache = Task {
            defer { enCours = false }
            let f = await Self.faits(Conversation.besoin(d, x), x.position)
            guard !Task.isCancelled, let i = messages.firstIndex(where: { $0.id == id }) else { return }
            let r = Conversation.repondre(d, x, faits: f)
            messages[i].reponse = r
            HistoriqueCoach.ajouter(q, r)
            montrer(r, rang: 0)
            if Reformulation.active, r.source != .limite, let t = await Reformulation.dire(r.texte, niveau: x.niveau), let i = messages.firstIndex(where: { $0.id == id }) { messages[i].reformule = t }
        }
    }
    /// Une analyse impossible laisse les faits vides : le coach le dit au lieu d'inventer.
    private static func faits(_ b: Conversation.Besoin, _ p: Position) async -> FaitsMoteur {
        var f = FaitsMoteur(), coup: Coup?
        switch b { case .rien: return f; case .lignes: break; case .lignesEt(let c): coup = c }
        f.lignes = (try? await Regie.commune.evaluer(Partie(depart: p), limite: .noeuds(700_000), multiPV: 3))?.lignes ?? []
        if let coup, !p.apres(coup).coupsLegaux().isEmpty { f.apres = (try? await Regie.commune.evaluer(Partie(depart: p.apres(coup)), limite: .noeuds(500_000)))?.premiere }
        return f
    }
    func montrer(_ r: ReponseConversation, rang n: Int) { montre = r; rang = min(max(0, n), r.variante.count) }
    func avancer(a n: Int) { rang = min(max(0, n), longueur) }
    func revenir() { montre = nil; rang = 0 }
    /// Le joueur bouge une pièce : la discussion continue sur la nouvelle position.
    func jouer(_ c: Coup) {
        let p = position
        guard p.estLegal(c) else { return }
        Retours.commun.jouer(c, dans: p); depart = p.apres(c); revenir()
    }
    func developper(_ m: Message) { if let i = messages.firstIndex(where: { $0.id == m.id }) { messages[i].developpe.toggle() } }
    func arreter() { tache?.cancel(); enCours = false }
    func effacer() { arreter(); messages = []; revenir() }

    /// Ajoute la position aux révisions du joueur. Renvoie `false` si elle y est déjà.
    static func reviser(_ r: ReponseConversation, _ c: Coup, dans m: Magasin = .commun) -> Bool {
        let id = "erreur-coach-\(r.depart.fen)"
        guard m.cartes[id] == nil, r.depart.estLegal(c) else { return false }
        m.enregistrer(Revision(id: id, sujet: .erreur(fen: r.depart.fen, solution: [c.uci], theme: nil, partie: ""), suivi: CarteRevision()))
        return true
    }
}

extension ProfilResume {
    /// Photographie de la progression réelle.
    static var actuel: ProfilResume {
        let s = SuiviJoueur.commun, d = Profil.commun.d
        let g = Dictionary(grouping: Magasin.commun.parties.filter { $0.camp != nil && $0.score != nil && $0.ouverture != nil }) { String($0.ouverture!.split(separator: ":")[0]).trimmingCharacters(in: .whitespaces) }
        return ProfilResume(habitudes: s.habitudes, competences: s.competences, seance: Planificateur.composer(minutes: d.dureeSeance, etat: .actuel).map(\.titre),
                            ouvertures: g.map { .init(nom: $0.key, parties: $0.value.count, taux: $0.value.reduce(0) { $0 + $1.score! } / Double($0.value.count)) },
                            conseillees: Array(Contenus.ouvertures.filter { $0.niveau.rawValue <= d.niveauOuvert }.sorted { ($0.niveau.rawValue, $1.id) > ($1.niveau.rawValue, $0.id) }.prefix(3).map(\.nom)))
    }
}
