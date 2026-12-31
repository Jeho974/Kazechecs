import Foundation
import Moteurs
import ReglesEchecs
import Testing
@testable import Coach

/// Coup analysé écrit à la main : évaluations en centipions vues par le joueur.
private func faute(_ fen: String, _ coup: String, _ avant: Int, _ apres: Int, mieux: String, punition: String, matAvant: Int? = nil, matApres: Int? = nil, phase: PhaseJeu? = nil) -> CoupAnalyse {
    let p = try! Position(fen: fen), a = Evaluation(centipions: avant, mat: matAvant), b = Evaluation(centipions: apres, mat: matApres), perte = Classement.perte(avant: a, apres: b)
    func l(_ s: String) -> [Coup] { s.split(separator: " ").compactMap { Coup(uci: $0) } }
    return CoupAnalyse(indice: 0, position: p, coup: Coup(uci: coup)!, avant: a, apres: b, meilleure: l(mieux), refutation: l(punition), perte: perte,
                       qualite: Classement.qualite(perte: perte, estMeilleur: false, avant: a), phase: phase ?? PhaseJeu.de(p))
}
private func noms(_ a: CoupAnalyse, _ t: (Double, Double)? = nil) -> [Faiblesse] { DetecteurErreurs.reconnaitre(a, temps: t.map { (reste: $0.0, depart: $0.1) }).map(\.faiblesse) }

struct FaiblessesTests {
    @Test func pieceLaisseeEnPrise() {
        // Le cavalier va sur une case battue par un pion.
        let a = faute("4k3/3p4/8/8/8/5N2/PPP5/4K3 w - - 0 1", "f3d4", 300, 300, mieux: "f3e5", punition: "", phase: .finale)
        #expect(noms(a).isEmpty)
        let b = faute("r3k3/pp3p2/4p3/8/8/5N2/PPP5/R3K3 w - - 0 1", "f3e5", 300, -50, mieux: "f3d4", punition: "f7f6 a2a3 f6e5", phase: .milieu)
        // f6 attaque sans prendre : aucune pièce n'est « en prise » tout de suite, l'app ne l'affirme pas.
        #expect(!noms(b).contains(.menaceIgnoree))
        let c = faute("r3k3/pp6/3p1p2/8/8/5N2/PPP5/R3K3 w - - 0 1", "f3e5", 300, -50, mieux: "f3d4", punition: "d6e5 a2a3 a7a6", phase: .milieu)
        #expect(noms(c).first == .pieceEnPrise)
    }
    @Test func menaceIgnoreePuisExploitee() {
        // La tour d8 attaque déjà le fou d3, sans défense.
        let a = faute("3r2k1/5ppp/8/8/8/3B4/PP3PPP/6K1 w - - 0 1", "a2a3", 0, -400, mieux: "d3e2", punition: "d8d3 b2b4 d3a3", phase: .milieu)
        #expect(noms(a).contains(.menaceIgnoree) && noms(a).contains(.pieceEnPrise))
        #expect(ExerciceErreur.possibles(a).contains(.menace) && ExerciceErreur.menace(a)?.coup.uci == "d8d3")
    }
    @Test func matManque() {
        let a = faute("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1", "h2h3", 30000, 600, mieux: "d1d8", punition: "g7g6", matAvant: 1)
        #expect(noms(a).first == .matManque)
        // Un mat gardé, même plus lent, n'est pas un mat manqué.
        let b = faute("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1", "h2h3", 30000, 30000, mieux: "d1d8", punition: "g7g6", matAvant: 1, matApres: 4)
        #expect(!noms(b).contains(.matManque))
    }
    @Test func fourchetteManquee() {
        let a = faute("r3k3/8/8/3N4/8/8/PP6/4K3 w - - 0 1", "a2a3", 700, 100, mieux: "d5c7 e8d7 c7a8 d7c8", punition: "a8a5", phase: .milieu)
        #expect(DetecteurErreurs.reconnaitre(a).contains(.init(.fourchette, .manquee)))
    }
    @Test func echangePerdant() {
        // La tour prend un pion défendu.
        let a = faute("4k3/8/4p3/3p4/8/8/PP6/3RK3 w - - 0 1", "d1d5", 200, -300, mieux: "e1d2", punition: "e6d5 e1d2 e8d7", phase: .milieu)
        #expect(noms(a) == [.echangeDefavorable])
    }
    @Test func ouvertureNegligee() {
        let dame = faute("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2", "d1h5", 30, -120, mieux: "g1f3", punition: "b8c6")
        #expect(noms(dame) == [.dameSortie])
        let pion = faute("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3", "h2h4", 30, -120, mieux: "f1b5", punition: "g8f6")
        #expect(noms(pion) == [.developpement])
    }
    @Test func pionsEtFinale() {
        // Prendre avec le pion c isole a2 et double la colonne b.
        #expect(DetecteurErreurs.pionsFaibles(.blanc, try! Position(fen: "4k3/8/8/8/8/1P6/PP6/4K3 w - - 0 1")) == 1)
        #expect(DetecteurErreurs.pionsFaibles(.blanc, try! Position(fen: "4k3/8/8/8/8/8/P1P4P/4K3 w - - 0 1")) == 3)
        let f = faute("8/8/8/4k3/8/8/4P3/4K3 w - - 0 1", "e2e4", 200, 0, mieux: "e1f2", punition: "e5e4")
        #expect(noms(f).contains(.finale))
    }
    @Test func avantageEtTemps() {
        let a = faute("r3k3/pp6/3p1p2/8/8/5N2/PPP5/R3K3 w - - 0 1", "f3e5", 500, 0, mieux: "f3d4", punition: "d6e5", phase: .milieu)
        #expect(noms(a).contains(.avantagePerdu) && !noms(a).contains(.tempsPresse) && noms(a, (6, 180)).contains(.tempsPresse) && !noms(a, (60, 180)).contains(.tempsPresse))
    }
    @Test func bonCoupSansReproche() {
        let a = faute("r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3", "f1c4", 30, 25, mieux: "f1b5", punition: "g8f6")
        #expect(noms(a, (5, 300)).isEmpty)
    }
    @Test func isoleeOuRecurrente() {
        let e = (ErreurReconnue(.clouage, .subie), perte: 20.0), f = (ErreurReconnue(.finale, .commise), perte: 60.0), j = Date(timeIntervalSince1970: 0)
        let h = Habitude.resumer([(j, [e, f]), (j, [e]), (j, [e]), (j, [])])
        #expect(h.map(\.faiblesse) == [.clouage, .finale] && h[0].estRecurrente && !h[1].estRecurrente && h[0].parties == 3 && h[0].surParties == 4)
        // Trois fois dans la même partie : un accident, pas une habitude.
        #expect(!Habitude.resumer([(j, [e, e, e]), (j, [])])[0].estRecurrente)
    }
    @Test func tempsRestant() { #expect(Rythme.restants([10, 20, 5, 400], depart: 60, increment: 2) == [52, 42, 49, 2]) }
}

struct CompetencesTests {
    private let j = Date(timeIntervalSince1970: 1_000_000)
    @Test func rienSansDonnees() {
        let l = ProfilCompetences.calculer([])
        #expect(l.count == 17 && l.allSatisfy { $0.score == nil && $0.confiance == 0 && $0.evolution == nil && $0.priorite == 0 })
        // Deux parties ne suffisent pas à noter.
        #expect(ProfilCompetences.calculer([Preuve(.vision, j, .partie(100)), Preuve(.vision, j, .partie(0))])[0].score == nil)
    }
    @Test func scoreFiabiliteEvolution() {
        let l = (0..<12).map { Preuve(.vision, j.addingTimeInterval(Double($0) * 86400), .partie($0 < 6 ? 0 : 100)) }, s = ProfilCompetences.calculer(l.shuffled())[0]
        #expect(abs(s.score! - 50) < 1e-9 && abs(s.evolution! - 100) < 1e-9 && s.parties == 12 && s.fiabilite == .moyenne && s.derniere == l.last!.date)
    }
    @Test func puzzlesPlusDursValentPlus() {
        func t(_ d: Double, _ r: Int) -> Double { ProfilCompetences.calculer((0..<20).flatMap { ProfilCompetences.puzzle(themes: ["fork"], difficulte: d, reussi: $0 < r, date: j) }).first { $0.competence == .tactique }!.score! }
        #expect(t(1000, 10) == 30 && t(1600, 10) == 60 && t(1000, 15) > 30 && t(1000, 5) < 30)
    }
    @Test func themesRanges() {
        func c(_ t: String...) -> Set<Competence> { Set(ProfilCompetences.puzzle(themes: t, difficulte: 1000, reussi: true, date: j).map(\.competence)) }
        #expect(c("fork") == [.tactique] && c("mateIn3") == [.tactique, .calcul, .attaque] && c("rookEndgame") == [.tactique, .finales] && c("defensiveMove") == [.tactique, .defense])
    }
    /// Partie réelle, sans moteur : chaque coup reçoit une évaluation plate.
    @Test func preuvesDUnePartie() throws {
        let g = try LecteurPGN.lire("1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6 8. c3 O-O 9. h3 Na5 10. Bc2 c5 11. d4 Qc7 12. Nbd2 cxd4 13. cxd4 Nc6 14. Nb3 a5 15. Be3 a4 16. Nbd2 Bd7 *").partie
        let zero = Evaluation(centipions: 0)
        let coups = g.coups.enumerated().map { i, c in CoupAnalyse(indice: i, position: g.positions[i], coup: c, avant: zero, apres: zero, meilleure: [c], refutation: [], perte: 0, qualite: i < 6 ? .theorie : .meilleur, phase: PhaseJeu.de(g.positions[i])) }
        let o = PartieObservee(date: j, camp: .blanc, coups: coups, precision: 88, resultat: 1), p = o.preuves
        func valeurs(_ c: Competence) -> [Preuve.Genre] { p.filter { $0.competence == c }.map(\.genre) }
        #expect(o.erreurs.isEmpty && valeurs(.vision) == [.partie(100)] && valeurs(.precision) == [.partie(88)] && valeurs(.developpement) == [.partie(100)])
        // Ni avantage net ni pendule : ces compétences restent sans preuve.
        #expect(valeurs(.conversion).isEmpty && valeurs(.temps).isEmpty && valeurs(.finales).isEmpty && !valeurs(.ouvertures).isEmpty)
    }
}

struct LeconsTests {
    private let a = faute("3r2k1/5ppp/8/8/8/3B4/PP3PPP/6K1 w - - 0 1", "a2a3", 0, -400, mieux: "d3e2 d8d2 b2b3 g7g6 g1f1", punition: "d8d3 b2b4 d3a3", phase: .milieu)
    @Test func troisNiveaux() {
        let e = DetecteurErreurs.reconnaitre(a), n = NiveauExplication.allCases.map { Explicateur.repondre(a, niveau: $0, erreurs: e) }
        #expect(n[0].count <= n[1].count && n[1].count < n[2].count)
        #expect(n.allSatisfy { l in l.contains { $0.question == .pourquoi } && l.contains { $0.question == .meilleur } && l.contains { $0.question == .reconnaitre } && l.contains { $0.question == .menace } })
        // Le niveau simple ne donne ni variante ni évaluation chiffrée.
        #expect(!n[0].contains { $0.texte.contains("1.") || $0.texte.contains("Suite") })
        #expect(n[2].contains { $0.question == .plan } && n[2].contains { $0.question == .reponse })
        // Chaque flèche est un coup possible dans la position annoncée.
        for r in n.flatMap(\.self) {
            let p = r.vue == .avant ? a.position : r.vue == .apres ? a.position.apres(a.coup) : a.position.apres(a.meilleure[0])
            for f in r.fleches { #expect(p.estLegal(f) || p.passer()?.estLegal(f) == true, "\(r.question) \(f)") }
        }
    }
    @Test func reponsesAcceptees() {
        let egal = Evaluation(centipions: 0), mieux = Evaluation(centipions: 400), mat = Evaluation(centipions: 30000, mat: 2)
        #expect(ExerciceErreur.meilleurCoup.accepte(avant: egal, apres: Evaluation(centipions: -30)) && !ExerciceErreur.meilleurCoup.accepte(avant: egal, apres: Evaluation(centipions: -200)))
        #expect(ExerciceErreur.convertir.accepte(avant: mieux, apres: Evaluation(centipions: 380)) && !ExerciceErreur.convertir.accepte(avant: mieux, apres: egal))
        // Un gain sans mat ne suffit pas quand il fallait mater.
        #expect(!ExerciceErreur.mat.accepte(avant: mat, apres: Evaluation(centipions: 1400)) && ExerciceErreur.mat.accepte(avant: mat, apres: Evaluation(centipions: 30000, mat: 3)))
    }
    @Test func difficulteSelonMaia() {
        var b = a
        #expect(ExerciceErreur.difficulte(b, elo: 1200) == 1350)
        b.humainMeilleur = 0.5; #expect(ExerciceErreur.difficulte(b, elo: 1200) == 1200)
        b.humainMeilleur = 0.1; #expect(ExerciceErreur.difficulte(b, elo: 1200) > 1500)
    }
}
