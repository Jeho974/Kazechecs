import Foundation
import Progression
import ReglesEchecs
import SwiftData
import Testing
@testable import KazEchecs

extension Profil {
    /// Profil isolé, sans effet sur celui de l'app.
    static func essai() -> Profil { Profil(UserDefaults(suiteName: "essai-\(UUID().uuidString)")!) }
}
extension Magasin {
    static func memoire() throws -> ModelContainer { try ModelContainer(for: Fiche.self, configurations: ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)) }
    static func essai(_ c: ModelContainer? = nil, _ p: Profil = .essai(), dossier: URL = .temporaryDirectory.appending(path: UUID().uuidString)) throws -> Magasin {
        Magasin(conteneur: try c ?? memoire(), profil: p, dossier: dossier)
    }
}

/// Restauration : tout passe, ou rien ne change.
@MainActor struct SauvegardeTests {
    private struct Panne: Error {}
    private func partie(_ id: String, _ coups: String = "e2e4 e7e5 g1f3") -> PartieJouee {
        PartieJouee(id: id, blancs: "Toi", noirs: "Zoé", camp: .blanc, coups: coups, resultat: .blancs, cadence: "5 + 0", categorie: "blitz")
    }
    private func rempli(_ p: Profil = .essai()) throws -> Magasin {
        let m = try Magasin.essai(nil, p)
        m.enregistrer(partie("a")); m.enregistrer(partie("b", "d2d4 d7d5"))
        m.terminer(lecon: "fourchette", score: 0.8)
        m.enregistrer(PuzzleFait(puzzle: "x", classement: 1200, reussi: true, themes: ["fork"], mode: "adaptatif", classementApres: 950))
        m.enregistrer(Revision(id: "puzzle-x", sujet: .puzzle("x"), suivi: CarteRevision()))
        m.enregistrer(Revision(id: "e", sujet: .erreur(fen: Position.initiale.fen, solution: ["e2e4"], theme: nil, partie: "a"), suivi: CarteRevision()))
        m.noter(finale: "lucena", reussie: true)
        p.d.niveauOuvert = 4; p.d.badges = ["premiere": Date(timeIntervalSinceReferenceDate: 5)]
        return m
    }
    /// Modifie le JSON d'une sauvegarde.
    private func modifier(_ d: Data, _ f: (inout [String: Any]) -> Void) throws -> Data {
        var o = try #require(try JSONSerialization.jsonObject(with: d) as? [String: Any])
        f(&o)
        return try JSONSerialization.data(withJSONObject: o)
    }

    @Test func surDisqueEtRetour() throws {
        let u = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store"), config = ModelConfiguration(url: u)
        let source = try rempli().sauvegarde(), p = Profil.essai()
        do {
            let m = try Magasin.essai(ModelContainer(for: Fiche.self, configurations: config), p)
            m.enregistrer(partie("ancienne", "c2c4"))
            // Même clé, autre contenu : l'élément doit être remplacé, pas refusé.
            m.enregistrer(partie("a", "f2f4"))
            try m.restaurer(Sauvegarde.controler(source).sauvegarde)
            #expect(Set(m.parties.map(\.id)) == ["a", "b"] && m.dateSecours != nil && p.d.niveauOuvert == 4)
            try m.annulerRestauration()
            #expect(Set(m.parties.map(\.id)) == ["a", "ancienne"] && m.parties.first { $0.id == "a" }?.coups == "f2f4" && p.d.niveauOuvert == 1)
            try m.restaurer(Sauvegarde.controler(source).sauvegarde)
        }
        let n = try Magasin.essai(ModelContainer(for: Fiche.self, configurations: config), p)
        #expect(Set(n.parties.map(\.coups)) == ["e2e4 e7e5 g1f3", "d2d4 d7d5"] && n.cartes.count == 2 && n.lecons.count == 1 && n.finales.count == 1 && n.illisibles == 0)
        #expect(p.d.badges.count == 1)
    }
    @Test func echecDEcriture() throws {
        let p = Profil.essai(), c = try Magasin.memoire(), m = try Magasin.essai(c, p)
        m.enregistrer(partie("ancienne", "c2c4"))
        let s = try Sauvegarde.controler(rempli().sauvegarde()).sauvegarde
        m.valider = { _ in throw Panne() }
        #expect(throws: Sauvegarde.Erreur.self) { try m.restaurer(s) }
        #expect(m.parties.map(\.id) == ["ancienne"] && m.lecons.isEmpty && p.d.niveauOuvert == 1)
        // Rien n'a fui dans la base, et la suite fonctionne.
        #expect(try Magasin.essai(c, p).parties.map(\.id) == ["ancienne"])
        m.valider = { try $0.save() }
        try m.restaurer(s)
        #expect(m.parties.count == 2 && p.d.niveauOuvert == 4)
    }
    @Test func fichiersRefuses() throws {
        let d = try rempli().sauvegarde()
        #expect(throws: Sauvegarde.Erreur.vide) { try Sauvegarde.controler(Data()) }
        for x in [Data("{}".utf8), Data("pas du JSON".utf8), d.prefix(d.count / 2), Data("[1,2]".utf8), Data(#"{"version":1}"#.utf8)] {
            #expect(throws: Sauvegarde.Erreur.illisible) { try Sauvegarde.controler(x) }
        }
        #expect(throws: Sauvegarde.Erreur.tropRecente(99)) { try Sauvegarde.controler(modifier(d) { $0["version"] = 99 }) }
    }
    @Test func elementsIncoherents() throws {
        let d = try modifier(rempli().sauvegarde()) { o in
            var l = o["parties"] as! [[String: Any]]
            l.append(l[0])
            var illegale = l[0]; illegale["id"] = "z"; illegale["coups"] = "e2e5"
            var position = l[0]; position["id"] = "y"; position["fen"] = "8/8/8/8 w - - 0 1"
            var sansNom = l[0]; sansNom["id"] = ""
            l += [illegale, position, sansNom, ["abime": true]]
            o["parties"] = l
            var p = o["profil"] as! [String: Any]
            p["puzzles"] = "abîmé"; p["niveauOuvert"] = 88
            o["profil"] = p
        }
        let c = try Sauvegarde.controler(d)
        #expect(c.sauvegarde.parties.count == 2 && c.doublons == 1 && c.ignores == 4)
        #expect(c.sauvegarde.profil.niveauOuvert == 6 && c.sauvegarde.profil.puzzles.classement == 900 && c.sauvegarde.profil.badges.count == 1)
        let m = try Magasin.essai()
        try m.restaurer(c.sauvegarde)
        #expect(m.parties.count == 2)
    }
    /// Fichier tel que l'écrit la version 1.0.0, sans les champs ajoutés depuis.
    @Test func versionUn() throws {
        let t = #"""
        {"version":1,"date":800000000,"profil":{"accueilFait":true,"puzzles":{"classement":1234,"deviation":80,"volatilite":0.06},"niveauOuvert":3,"pseudoLichess":"zoe"},
        "parties":[{"id":"https://lichess.org/AbCdEf12","date":800000000,"blancs":"Zoe","noirs":"Bob","camp":0,"coups":"e2e4 e7e5","resultat":"1-0","cadence":"5 + 0","categorie":"blitz","coach":false,"favori":true,"origine":"lichess"}],
        "lecons":[{"id":"fourchette","date":800000000,"score":1,"fois":2}],"puzzles":[],"cartes":[],"finales":[],"jours":[{"id":"9000","date":800000000,"minutes":12,"puzzles":3,"lecons":1,"parties":0}]}
        """#
        let c = try Sauvegarde.controler(Data(t.utf8)), p = Profil.essai(), m = try Magasin.essai(nil, p)
        #expect(c.ignores == 0)
        try m.restaurer(c.sauvegarde)
        #expect(m.parties.first?.favori == true && m.parties.first?.nature == nil && m.jours[9000]?.puzzles == 3)
        #expect(p.d.puzzles.classement == 1234 && p.d.niveauOuvert == 3 && p.d.pseudoLichess == "zoe" && p.d.dureeSeance == 20)
    }
    /// L'app est fermée entre la transaction et l'application du profil.
    @Test func interruptionAvantLeProfil() throws {
        let c = try Magasin.memoire(), x = ModelContext(c), p = Profil.essai()
        var d = Profil.Donnees(); d.niveauOuvert = 5
        x.insert(Fiche(genre: "profil-en-attente", cle: "", date: .now, donnees: try JSONEncoder().encode(d)))
        try x.save()
        _ = try Magasin.essai(c, p)
        #expect(p.d.niveauOuvert == 5)
        #expect(try ModelContext(c).fetchCount(FetchDescriptor<Fiche>()) == 0)
    }
    @Test func elementsIllisiblesConserves() throws {
        let c = try Magasin.memoire(), x = ModelContext(c)
        x.insert(Fiche(genre: PartieJouee.genre, cle: "futur", date: .now, donnees: Data("{}".utf8)))
        try x.save()
        let m = try Magasin.essai(c)
        #expect(m.illisibles == 1 && m.parties.isEmpty)
        try m.restaurer(Sauvegarde.controler(rempli().sauvegarde()).sauvegarde)
        #expect(m.illisibles == 1 && m.parties.count == 2)
    }
    @Test func profilIllisibleMisDeCote() throws {
        let u = try #require(UserDefaults(suiteName: "essai-\(UUID().uuidString)"))
        u.set(Data("abîmé".utf8), forKey: "profil")
        let p = Profil(u)
        p.d.niveauOuvert = 2
        #expect(u.data(forKey: "profil-illisible") == Data("abîmé".utf8))
    }
    @Test func grosHistorique() async throws {
        let m = try Magasin.essai()
        m.ajouter((0..<1500).map { partie("p\($0)", "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7") })
        let d = try m.sauvegarde(), n = try Magasin.essai()
        try n.restaurer(try await Sauvegarde.controlerEnFond(d).sauvegarde)
        #expect(n.parties.count == 1500)
    }

    // MARK: Import

    @Test func importSansDoublons() async throws {
        let m = try Magasin.essai()
        var ancienne = partie("https://lichess.org/AbCdEf12", "e2e4 e7e5")
        ancienne.origine = .lichess; ancienne.blancs = "Ana"; ancienne.noirs = "Bob"
        m.enregistrer(ancienne)
        func t(_ e: String, _ c: String) -> String { "[White \"Ana\"]\n[Black \"Bob\"]\n[UTCDate \"2026.11.05\"]\n[UTCTime \"10:20:30\"]\n\(e)\n\n\(c) *\n\n" }
        let jouee = partie("x1")
        m.enregistrer(jouee)
        let pgn = t("[Site \"https://lichess.org/AbCdEf12\"]", "1. e4 e5") + t("[Site \"https://lichess.org/AbCdEf13\"]", "1. e4 e5") + t("[Round \"1\"]", "1. d4 d5") + t("[Round \"1\"]", "1. d4 d5")
            + t("[Round \"2\"]", "1. d4 d5") + t("", "1. e4 Zz9") + t("[Variant \"Chess960\"]", "1. e4") + ArbrePartie(jouee).pgn()
        let l = await LectureImport.decouper(.fichier(Data(pgn.utf8)))
        let r = try await LectureImport.lire(l, origine: .pgn, pseudos: ["bob"], connus: m.doublons)
        #expect(l.count == 8 && r.parties.count == 3 && r.doublons == 3 && r.illisibles == 2)
        #expect(r.parties.allSatisfy { $0.camp == .noir })
        m.ajouter(r.parties)
        #expect(m.parties.count == 5 && m.parties.contains { $0.id == "https://lichess.org/AbCdEf13" })
        let encore = try await LectureImport.lire(l, origine: .pgn, pseudos: [], connus: m.doublons)
        #expect(encore.parties.isEmpty && encore.doublons == 6)
    }
    @Test func importAnnule() async throws {
        let l = [String](repeating: "[White \"A\"]\n\n1. e4 e5 2. Nf3 Nc6 *", count: 20_000)
        let t = Task { try await LectureImport.lire(l, origine: .pgn, pseudos: [], connus: Doublons()) }
        try await Task.sleep(for: .milliseconds(20))
        t.cancel()
        await #expect(throws: CancellationError.self) { try await t.value }
    }
}

/// Temps d'ouverture d'un historique de plusieurs années.
@MainActor struct OuvertureTests {
    @Test func ouvertureDUnGrosHistorique() throws {
        let u = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store"), config = ModelConfiguration(url: u)
        do {
            let m = try Magasin.essai(ModelContainer(for: Fiche.self, configurations: config))
            m.ajouter((0..<3000).map { PartieJouee(id: "p\($0)", blancs: "Toi", noirs: "Zoé", camp: .blanc, coups: String(repeating: "g1f3 g8f6 f3g1 f6g8 ", count: 18), resultat: .nulle, cadence: "5 + 0", categorie: "blitz") })
        }
        let t = ContinuousClock.now
        let m = try Magasin.essai(ModelContainer(for: Fiche.self, configurations: config))
        let d = ContinuousClock.now - t
        #expect(m.parties.count == 3000 && m.illisibles == 0)
        print("MESURE ouverture de 3 000 parties : \(d)")
        #expect(d < .seconds(5))
    }
}
