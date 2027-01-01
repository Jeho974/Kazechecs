import Foundation
import Testing
@testable import Progression

struct GlickoTests {
    /// Exemple chiffré de l'article de Glickman.
    @Test func exempleDeReference() {
        let j = Glicko2(classement: 1500, deviation: 200, volatilite: 0.06)
        let r = j.apres([.init(classement: 1400, deviation: 30, score: 1), .init(classement: 1550, deviation: 100, score: 0), .init(classement: 1700, deviation: 300, score: 0)])
        #expect(abs(r.classement - 1464.06) < 0.05)
        #expect(abs(r.deviation - 151.52) < 0.05)
        #expect(abs(r.volatilite - 0.05999) < 0.0001)
    }
    @Test func converge() {
        var g = Glicko2(), h = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            let p = g.classement + .random(in: -100...100, using: &h)
            g = g.apres(puzzle: Int(p), reussi: .random(in: 0...1, using: &h) < 1 / (1 + pow(10, (p - 1700) / 400)))
        }
        #expect(abs(g.classement - 1700) < 200)
        #expect(!g.estProvisoire)
    }
}

struct RepetitionTests {
    @Test func lesIntervallesGrandissent() {
        var c = CarteRevision(echeance: .now), avant = 0.0, d = Date.now
        for _ in 0..<6 { c = c.apres(.facile, le: d); #expect(c.intervalle > avant); avant = c.intervalle; d = c.echeance }
        #expect(c.estAcquise && c.intervalle <= 365)
        let o = c.apres(.oubli, le: d)
        #expect(o.echeance.timeIntervalSince(d) == 600 && o.aisance < c.aisance && o.succes == 0)
        #expect(c.apres(.hesitation, le: d).intervalle <= c.apres(.facile, le: d).intervalle)
    }
}

struct SeanceTests {
    @Test(arguments: Planificateur.durees) func tientDansLeTemps(_ m: Int) {
        var e = EtatJoueur()
        e.erreursDues = 9; e.puzzlesDus = 12; e.ouverturesDues = 20; e.prochaineLecon = "clouage"; e.finale = "lucena"
        e.themes = [.init(theme: "fork", reussis: 1, rates: 7), .init(theme: "pin", reussis: 9, rates: 1)]
        e.leconsDesThemes = ["fork": "fourchette"]
        let s = Planificateur.composer(minutes: m, etat: e)
        #expect(!s.isEmpty && s.reduce(0) { $0 + $1.minutes } <= m)
        #expect(Set(s).count == s.count)
        if m == 30 { #expect(s.contains(.lecon(id: "fourchette")) && s.contains(.puzzles(nombre: 5, theme: "fork"))) }
    }
    @Test(arguments: Planificateur.durees) func remplitLeTemps(_ m: Int) {
        // Joueur sans historique : la séance n'est ni vide ni trop courte.
        var e = EtatJoueur(); e.prochaineLecon = "valeur"; e.finale = "lucena"
        for o in [nil] + ObjectifJoueur.allCases {
            e.objectif = o
            let t = Planificateur.composer(minutes: m, etat: e).reduce(0) { $0 + $1.minutes }
            #expect(t <= m && Double(t) >= 0.75 * Double(m), "\(m) min, \(String(describing: o)) : \(t)")
        }
    }
    @Test func pointsFaiblesSeRelaient() {
        var e = EtatJoueur()
        e.cibles = [.init(theme: "fork", lecon: nil), .init(theme: "pin", lecon: nil), .init(theme: "skewer", lecon: nil)]
        let t = (0..<3).map { j -> String? in e.jour = j; for case .puzzles(_, let t?) in Planificateur.composer(minutes: 20, etat: e) { return t }; return nil }
        #expect(Set(t) == ["fork", "pin", "skewer"])
        let l = Planificateur.composer(minutes: 60, etat: e).count { if case .puzzles(_, .some) = $0 { true } else { false } }
        #expect(l == 2)
    }
    @Test func objectifTactiqueSansPartie() {
        var e = EtatJoueur(); e.objectif = .tactique
        #expect(!Planificateur.composer(minutes: 30, etat: e).contains { if case .partie = $0 { true } else { false } })
    }
    @Test func seanceAdaptee() {
        let l: [EtapeSeance] = [.puzzles(nombre: 5, theme: "fork"), .partie(minutes: 10)]
        let n = Planificateur.adapter(l, apres: 0, reussis: 1, rates: 4, lecon: "fourchette")
        #expect(n == [l[0], .lecon(id: "fourchette"), l[1]] && Planificateur.adapter(n, apres: 0, reussis: 1, rates: 4, lecon: "fourchette") == n)
        #expect(Planificateur.adapter(l, apres: 0, reussis: 4, rates: 1, lecon: "fourchette") == l && Planificateur.adapter(l, apres: 1, reussis: 0, rates: 5, lecon: "x") == l)
    }
    @Test func leconsARevoir() {
        var e = EtatJoueur(); e.leconsDues = ["a", "b", "c", "d"]; e.prochaineLecon = "x"
        func n(_ m: Int) -> Int { Planificateur.composer(minutes: m, etat: e).count { if case .revoirLecon = $0 { true } else { false } } }
        #expect(n(5) == 0 && n(10) == 1 && n(45) == 3)
        #expect(Planificateur.composer(minutes: 20, etat: e).contains(.lecon(id: "x")))
    }
    @Test func debutant() {
        var e = EtatJoueur(); e.prochaineLecon = "echiquier"
        let s = Planificateur.composer(minutes: 10, etat: e)
        #expect(s.first == .lecon(id: "echiquier"))
        #expect(s.count == 2)
    }
    @Test func pointFaibleDemandeAssezDEssais() {
        #expect(Planificateur.pointFaible([.init(theme: "fork", reussis: 0, rates: 3)]) == nil)
        #expect(Planificateur.pointFaible([.init(theme: "fork", reussis: 3, rates: 3), .init(theme: "pin", reussis: 1, rates: 5)])?.theme == "pin")
    }
    @Test func serie() {
        #expect(Serie.longueur([10, 9, 8], aujourdhui: 10) == 3)
        #expect(Serie.longueur([9, 8], aujourdhui: 10) == 2)
        #expect(Serie.longueur([10, 8, 7], aujourdhui: 10) == 3)
        #expect(Serie.longueur([10, 8, 6], aujourdhui: 10) == 2)
        #expect(Serie.longueur([], aujourdhui: 10) == 0)
        #expect(Serie.longueur([5], aujourdhui: 10) == 0)
    }
}

struct AdmissibiliteTests {
    @Test func seuleUnePartieSansAideCompte() {
        #expect(NaturePartie(aDeux: false, coach: false, positionChoisie: false) == .classee)
        #expect(NaturePartie(aDeux: false, coach: true, positionChoisie: false) == .entrainement)
        #expect(NaturePartie(aDeux: false, coach: false, assistee: true, positionChoisie: false) == .entrainement)
        #expect(NaturePartie(aDeux: false, coach: false, positionChoisie: true) == .position)
        #expect(NaturePartie(aDeux: true, coach: false, positionChoisie: false) == .libre)
        #expect(NaturePartie(aDeux: false, coach: false, positionChoisie: false, importee: true) == .importee)
        #expect(NaturePartie(aDeux: false, coach: false, positionChoisie: false, erreurTechnique: true) == .interrompue)
        #expect(NaturePartie.allCases.filter(\.compte) == [.classee])
    }
}

struct TestAdaptatifTests {
    private struct Hasard: RandomNumberGenerator { var e: UInt64; mutating func next() -> UInt64 { e = e &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return e ^ (e >> 29) } }
    /// Joueurs simulés : le test retrouve leur niveau, même mal annoncé.
    @Test(arguments: [500.0, 900, 1300, 1700, 2100]) func retrouveLeNiveau(_ vrai: Double) {
        var g = Hasard(e: UInt64(vrai)), ecarts: [Double] = [], questions = 0
        for _ in 0..<200 {
            var t = TestAdaptatif(attendu: 1000)
            while !t.termine {
                let d = t.cible
                t.noter(difficulte: d, juste: Double.random(in: 0..<1, using: &g) < 1 / (1 + pow(10, (d - vrai) / 400)))
            }
            ecarts.append(t.niveau - vrai); questions += t.reponses
            #expect((TestAdaptatif.minimum...TestAdaptatif.maximum).contains(t.reponses))
        }
        let biais = ecarts.reduce(0, +) / 200, typique = (ecarts.reduce(0) { $0 + $1 * $1 } / 200).squareRoot()
        #expect(abs(biais) < 170 && typique < 260, "biais \(biais), écart \(typique), \(questions / 200) questions")
    }
    @Test func toujoursJusteOuToujoursFaux() {
        var a = TestAdaptatif(), b = TestAdaptatif()
        let depart = a.confiance
        while !a.termine { a.noter(difficulte: a.cible, juste: true) }
        while !b.termine { b.noter(difficulte: b.cible, juste: false) }
        #expect(a.niveau > 1700 && b.niveau < 500 && a.confiance > depart && b.confiance > depart)
    }
}
