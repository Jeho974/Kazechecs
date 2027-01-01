import Foundation
import Progression
import ReglesEchecs

/// Fichier de sauvegarde de toute la progression.
nonisolated struct Sauvegarde: Codable {
    /// Format écrit par cette version. Un format plus récent est refusé, un plus ancien est converti.
    static let versionActuelle = 1

    var version = Sauvegarde.versionActuelle
    var date = Date.now
    var profil: Profil.Donnees
    var parties: [PartieJouee]
    var lecons: [LeconFaite]
    var puzzles: [PuzzleFait]
    var cartes: [Revision]
    var finales: [FinaleFaite]
    var jours: [JourActif]

    var nombre: Int { parties.count + lecons.count + puzzles.count + cartes.count + finales.count + jours.count }

    enum Erreur: Error, LocalizedError, Equatable {
        case vide, illisible, tropRecente(Int), copieImpossible, ecriture(String), verification, baseInaccessible
        var errorDescription: String? {
            switch self {
            case .vide: String(localized: "Ce fichier est vide. Rien n'a été modifié.")
            case .illisible: String(localized: "Ce fichier n'est pas une sauvegarde de KazÉchecs, ou il est abîmé. Rien n'a été modifié.")
            case .tropRecente: String(localized: "Cette sauvegarde vient d'une version plus récente de KazÉchecs. Mets l'app à jour, puis réessaie. Rien n'a été modifié.")
            case .copieImpossible: String(localized: "La copie de sécurité n'a pas pu être écrite. Vérifie l'espace libre de ton iPhone. Rien n'a été modifié.")
            case .ecriture(let t): String(localized: "L'enregistrement a échoué : \(t) Ta progression d'avant est intacte.")
            case .verification: String(localized: "Le résultat ne correspondait pas au fichier. Ta progression d'avant a été remise en place.")
            case .baseInaccessible: String(localized: "Ta progression n'a pas pu être ouverte. Ferme l'app, puis rouvre-la avant de continuer.")
            }
        }
    }

    /// Sauvegarde contrôlée, prête à être restaurée, et ce qu'il a fallu écarter.
    struct Controle: Sendable {
        var sauvegarde: Sauvegarde
        var ignores = 0
        var doublons = 0
    }

    /// Lit et vérifie tout le fichier, sans rien modifier dans l'app.
    static func controler(_ data: Data) throws -> Controle {
        guard !data.isEmpty else { throw Erreur.vide }
        struct Entete: Decodable { var version: Int? }
        let d = JSONDecoder()
        guard let v = (try? d.decode(Entete.self, from: data))?.version, v >= 1 else { throw Erreur.illisible }
        guard v <= versionActuelle else { throw Erreur.tropRecente(v) }
        // Les conversions d'anciens formats se placeront ici ; les champs ajoutés depuis la 1.0.0 sont facultatifs.
        guard let b = try? d.decode(Brute.self, from: data) else { throw Erreur.illisible }
        var c = Controle(sauvegarde: Sauvegarde(date: b.date ?? .now, profil: b.profil, parties: [], lecons: [], puzzles: [], cartes: [], finales: [], jours: []))
        func garder<T: Stockable>(_ l: [Essai<T>], _ valide: (inout T) -> Bool, _ fondre: (T, T) -> T = { $0.date >= $1.date ? $0 : $1 }) -> [T] {
            var par: [String: T] = [:], ordre: [String] = []
            for e in l {
                guard var x = e.valeur, !x.id.isEmpty, x.date.timeIntervalSinceReferenceDate.isFinite, valide(&x) else { c.ignores += 1; continue }
                if let y = par[x.id] { c.doublons += 1; par[x.id] = fondre(y, x) } else { par[x.id] = x; ordre.append(x.id) }
            }
            return ordre.map { par[$0]! }
        }
        c.sauvegarde.parties = garder(b.parties) { p in
            guard p.estCoherente else { return false }
            // Un bilan qui ne correspond pas aux coups est à refaire, la partie reste bonne.
            if let x = p.bilan, !x.convient(p) { p.bilan = nil }
            return true
        }
        c.sauvegarde.lecons = garder(b.lecons) { $0.score.isFinite && (0...1).contains($0.score) && $0.fois >= 0 }
        c.sauvegarde.puzzles = garder(b.puzzles) { !$0.puzzle.isEmpty && (0...4000).contains($0.classement) && $0.classementApres?.isFinite != false }
        c.sauvegarde.cartes = garder(b.cartes) { $0.estCoherente }
        c.sauvegarde.finales = garder(b.finales) { $0.reussites >= 0 && $0.essais >= $0.reussites && ($0.suite ?? 0) >= 0 }
        // Après un changement de fuseau, la version 1.0.0 pouvait écrire deux fois le même jour.
        c.sauvegarde.jours = garder(b.jours, { Int($0.id) != nil && $0.minutes.isFinite && $0.minutes >= 0 && min($0.puzzles, $0.lecons, $0.parties) >= 0 }) { a, b in
            JourActif(id: a.id, date: max(a.date, b.date), minutes: max(a.minutes, b.minutes), puzzles: max(a.puzzles, b.puzzles), lecons: max(a.lecons, b.lecons), parties: max(a.parties, b.parties))
        }
        if c.sauvegarde.nombre == 0, c.ignores > 0 { throw Erreur.illisible }
        return c
    }
    @concurrent static func controlerEnFond(_ data: Data) async throws -> Controle { try controler(data) }

    /// Élément lu à part : un seul élément abîmé ne condamne pas tout le fichier.
    private struct Essai<T: Decodable>: Decodable {
        var valeur: T?
        init(from decoder: Decoder) throws { valeur = try? T(from: decoder) }
    }
    private struct Brute: Decodable {
        var date: Date?
        var profil: Profil.Donnees
        var parties: [Essai<PartieJouee>], lecons: [Essai<LeconFaite>], puzzles: [Essai<PuzzleFait>], cartes: [Essai<Revision>], finales: [Essai<FinaleFaite>], jours: [Essai<JourActif>]
    }
}

nonisolated extension PartieJouee {
    /// La position de départ est valable et tous les coups sont légaux.
    var estCoherente: Bool {
        var d = Position.initiale
        if let fen { guard let p = try? Position(fen: fen) else { return false }; d = p }
        guard let g = Partie(depart: d, coupsUCI: coups.split(separator: " ").map(String.init)) else { return false }
        return temps.map { $0.count == g.coups.count && $0.allSatisfy(\.isFinite) } ?? true
    }
}

nonisolated extension BilanEnregistre {
    func convient(_ p: PartieJouee) -> Bool {
        let n = p.coups.split(separator: " ").count
        return coups.allSatisfy { (0..<n).contains($0.indice) } && evaluations.count <= n + 1
    }
}

nonisolated extension Revision {
    var estCoherente: Bool {
        guard suivi.intervalle.isFinite, suivi.aisance.isFinite, suivi.echeance.timeIntervalSinceReferenceDate.isFinite else { return false }
        switch sujet {
        case .puzzle(let p): return !p.isEmpty
        case .erreur(let fen, let solution, _, _):
            guard let p = try? Position(fen: fen) else { return false }
            return !solution.isEmpty && Partie(depart: p, coupsUCI: solution) != nil
        case .lecon(let id): return !id.isEmpty
        case .ouverture(let l): return !l.coups.isEmpty && Partie(coupsUCI: l.coups) != nil
        }
    }
}
