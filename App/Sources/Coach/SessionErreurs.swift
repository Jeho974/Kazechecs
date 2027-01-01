import Coach
import Foundation
import Moteurs
import Observation
import Progression
import ReglesEchecs

/// Sélection des positions à rejouer.
nonisolated struct FiltreErreurs: Hashable {
    var exercice: ExerciceErreur?
    var faiblesse: Faiblesse?
    /// Une seule position, désignée par sa carte.
    var une: String?
    /// Seulement ce qui est à revoir aujourd'hui.
    var dues = false
}

/// Rejoue les positions tirées des parties du joueur. Stockfish juge chaque réponse : plusieurs bons coups sont acceptés.
@Observable
final class SessionErreurs {
    enum Etat: Equatable { case chargement, resolution, verification, reussi, montre, vide, termine }

    let filtre: FiltreErreurs
    let objectif: Int?
    private(set) var etat = Etat.chargement
    private(set) var faute: FauteJoueur?
    private(set) var exercice = ExerciceErreur.meilleurCoup
    private(set) var position: Position = .initiale
    private(set) var dernier: Coup?
    private(set) var fleche: Coup?
    private(set) var marque: (Case, Marque)?
    private(set) var pieceIndice: Case?
    private(set) var message: String?
    private(set) var reussis = 0
    private(set) var rates = 0
    private(set) var restantes = 0

    private var file: [(FauteJoueur, Revision?)] = []
    private var carte: Revision?
    private var solution: Coup?
    private var avant: Evaluation?
    private var evaluation: Task<LigneAnalyse?, Never>?
    private var fautif = false
    private var aide = false

    init(_ f: FiltreErreurs, objectif: Int? = nil) { filtre = f; self.objectif = objectif }

    var total: Int { reussis + rates }
    /// Camp qui joue : l'adversaire quand il faut trouver sa menace.
    var camp: Couleur { let c = faute?.position.trait ?? .blanc; return exercice == .menace ? c.adverse : c }
    var orientation: Couleur { faute?.position.trait ?? .blanc }
    var camps: Set<Couleur> { etat == .resolution && position.trait == camp ? [camp] : [] }
    var fini: Bool { etat == .reussi || etat == .montre }

    func demarrer() async {
        guard etat == .chargement else { return }
        let s = SuiviJoueur.commun
        await s.actualiser()
        file = Self.choisir(filtre, s)
        suivant()
    }
    static func choisir(_ f: FiltreErreurs, _ s: SuiviJoueur) -> [(FauteJoueur, Revision?)] {
        if let u = f.une { return s.fautes[u].map { [($0, Magasin.commun.cartes[u])] } ?? s.mesErreurs.filter { $0.faute.id == u }.map { ($0.faute, $0.carte) } }
        // Un motif précis se travaille sur toutes les fautes reconnues, même celles qui n'ont pas de carte.
        var l: [(FauteJoueur, Revision?)] = f.faiblesse == nil ? s.mesErreurs.map { ($0.faute, $0.carte) } : s.fautes.values.sorted { ($0.date, $0.id) > ($1.date, $1.id) }.map { ($0, Magasin.commun.cartes[$0.id]) }
        if let x = f.faiblesse { l = l.filter { $0.0.reconnues.contains { $0.faiblesse == x } } }
        if let x = f.exercice { l = l.filter { $0.0.exercices.contains(x) } }
        if f.dues { l = l.filter { $0.1?.suivi.estDue() == true } }
        // À revoir d'abord, puis ce qui revient le plus tôt.
        return l.sorted { ($0.1?.suivi.echeance ?? .distantFuture) < ($1.1?.suivi.echeance ?? .distantFuture) }
    }
    func arreter() { evaluation?.cancel() }

    func suivant() {
        evaluation?.cancel()
        if let objectif, total >= objectif { etat = .termine; return }
        guard !file.isEmpty else { etat = total == 0 ? .vide : .termine; return }
        let (f, c) = file.removeFirst()
        restantes = file.count
        faute = f; carte = c
        // D'une révision à l'autre, la même position se travaille autrement.
        let n = c.map { $0.suivi.succes + $0.suivi.oublis } ?? 0
        exercice = filtre.exercice ?? (f.exercices.isEmpty ? .meilleurCoup : f.exercices[n % f.exercices.count])
        poser()
        fautif = false; aide = false
    }
    private func poser() {
        guard let f = faute else { return }
        position = exercice == .menace ? f.position.passer() ?? f.position : f.position
        solution = exercice == .menace ? f.analyse.flatMap { ExerciceErreur.menace($0)?.coup } : f.solution.first
        dernier = nil; fleche = nil; marque = nil; pieceIndice = nil; message = nil; avant = nil
        etat = .resolution
        if exercice != .menace { preparer() }
    }
    /// L'évaluation de départ se calcule pendant que le joueur réfléchit.
    private func preparer() {
        let g = Partie(depart: position)
        evaluation = Task { try? await Regie.commune.evaluer(g, limite: .noeuds(300_000)).premiere }
    }

    func jouer(_ c: Coup) {
        guard etat == .resolution, let f = faute, position.estLegal(c) else { return }
        pieceIndice = nil; fleche = nil
        let p = position, s = noter(c, dans: p)
        if exercice == .menace {
            if let a = f.analyse, ExerciceErreur.estMenace(c, a) { appliquer(c); reussir(String(localized: "Oui, l'adversaire menaçait \(s).")) }
            else { refuser(c, String(localized: "\(s) ne menace ni mat ni gain de matériel. Cherche encore.")) }
            return
        }
        if c == f.joue, p == f.position { refuser(c, String(localized: "C'est le coup de ta partie. Cherche autre chose.")); return }
        if p.apres(c).estMat { appliquer(c); reussir(String(localized: "Échec et mat !")); return }
        if c == solution, exercice != .mat { appliquer(c); reussir(String(localized: "\(s), c'est le meilleur coup !")); return }
        etat = .verification
        appliquer(c)
        let depart = evaluation, juste = c == solution
        Task {
            let a = await depart?.value
            var g = Partie(depart: p); g.jouer(c)
            // Pat ou matériel insuffisant : la partie s'arrête sur une nulle.
            let nulle = g.finAutomatique != nil
            var b: ResultatAnalyse?
            if !nulle { b = try? await Regie.commune.evaluer(g, limite: .noeuds(300_000)) }
            guard etat == .verification, faute?.id == f.id else { return }
            let apres = nulle ? Evaluation(centipions: 0) : b?.premiere?.evaluation.inverse
            guard let e = a?.evaluation ?? f.analyse?.avant, let apres else { rendre(p); refuser(c, String(localized: "Stockfish n'a pas pu vérifier ce coup. Réessaie.")); return }
            // La réponse déjà calculée lors du bilan reste juste, même si cette vérification plus courte ne revoit pas le mat.
            guard juste || exercice.accepte(avant: e, apres: apres) else {
                rendre(p)
                let r = b?.premiere, x = a.flatMap { a in r.map { Explicateur.expliquer(CoupAnalyse(essai: c, dans: p, avant: a, apres: $0, perte: Classement.perte(avant: e, apres: apres))) } }
                refuser(c, x?.permet ?? String(localized: "\(s) laisse échapper \(Int(Classement.perte(avant: e, apres: apres).rounded())) % de chances. Cherche encore."))
                return
            }
            if exercice == .mat, let r = b?.meilleur { poursuivre(r) } else { reussir(String(localized: "\(s) est un bon coup aussi.")) }
        }
    }
    /// Mat en plusieurs coups : l'adversaire se défend au mieux et le joueur continue.
    private func poursuivre(_ r: Coup) {
        message = String(localized: "Bien. Continue jusqu'au mat."); marque = nil
        Task {
            try? await Task.sleep(for: .milliseconds(Essais.actifs ? 50 : 400))
            guard etat == .verification else { return }
            appliquer(r)
            let g = Partie(depart: position)
            let l = try? await Regie.commune.evaluer(g, limite: .noeuds(300_000))
            guard etat == .verification else { return }
            solution = l?.meilleur
            evaluation = Task { l?.premiere }
            etat = .resolution
        }
    }
    private func rendre(_ p: Position) { position = p; dernier = nil; etat = .resolution }
    private func appliquer(_ c: Coup) { Retours.commun.jouer(c, dans: position); position = position.apres(c); dernier = c; marque = nil }
    private func reussir(_ t: String) {
        marque = dernier.map { ($0.arrivee, .juste) }; message = t
        Retours.commun.jouer(.juste)
        if !fautif { reussis += 1; planifier(aide ? .hesitation : .facile) }
        etat = .reussi
    }
    private func refuser(_ c: Coup, _ t: String) {
        Retours.commun.jouer(.faux)
        marque = (c.arrivee, .faux); message = t
        manquer()
    }
    private func manquer() { if !fautif { fautif = true; rates += 1; planifier(.oubli) } }

    func demanderIndice() {
        guard etat == .resolution, let s = solution else { return }
        aide = true
        if pieceIndice == nil { pieceIndice = s.depart } else { fleche = s }
    }
    func montrer() {
        guard etat == .resolution, let s = solution else { return }
        manquer()
        message = nil; marque = nil; pieceIndice = nil
        let t = noter(s, dans: position)
        appliquer(s)
        message = exercice == .menace ? String(localized: "L'adversaire menaçait \(t).") : String(localized: "Il fallait jouer \(t).")
        marque = (s.arrivee, .juste)
        etat = .montre
    }
    private func planifier(_ r: CarteRevision.Reponse) {
        Magasin.commun.noter { $0.puzzles += 1 }
        // Une réussite en avance ne repousse pas la révision ; un oubli la rapproche toujours.
        if var c = carte, r == .oubli || c.suivi.estDue() { c.suivi = c.suivi.apres(r); Magasin.commun.enregistrer(c); carte = c }
        Badges.verifier()
    }
}
