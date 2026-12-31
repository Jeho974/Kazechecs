import Contenus
import Moteurs
import Observation
import ReglesEchecs
import SwiftUI

/// Position à jouer contre Stockfish, avec un but à atteindre en un nombre de coups donné.
@Observable
final class DefiMoteur {
    enum Issue: Equatable { case reussi, rate(String) }
    let depart: Position
    let objectif: Exercice.Objectif
    let coupsMax: Int
    private(set) var partie: Partie
    private(set) var issue: Issue?
    private(set) var reflechit = false
    private(set) var indice: Coup?
    /// Aide croissante : 1 la pièce à jouer, 2 le coup, 3 la suite prévue.
    private(set) var aide = 0
    /// Suite calculée par Stockfish, en notation.
    private(set) var suite: String?
    /// Une aide a été demandée depuis le début.
    private(set) var aidee = false
    private var tache: Task<Void, Never>?

    init(_ p: Position, objectif: Exercice.Objectif, coupsMax: Int) {
        depart = p; self.objectif = objectif; self.coupsMax = coupsMax; partie = Partie(depart: p)
    }
    var camp: Couleur { depart.trait }
    var coupsJoues: Int { (partie.coups.count + 1) / 2 }
    var camps: Set<Couleur> { issue == nil && !reflechit && partie.position.trait == camp ? [camp] : [] }

    func recommencer() { arreter(); partie = Partie(depart: depart); issue = nil; oublierAide(); aidee = false }
    private func oublierAide() { indice = nil; aide = 0; suite = nil }
    func arreter() { tache?.cancel(); reflechit = false }

    func jouer(_ c: Coup) {
        guard issue == nil, partie.position.trait == camp else { return }
        let p = partie.position
        guard partie.jouer(c) else { return }
        oublierAide()
        Retours.commun.jouer(c, dans: p)
        if juger() { return }
        reflechit = true
        let g = partie
        tache = Task { [weak self] in
            let r = try? await Regie.commune.evaluer(g, limite: .noeuds(150_000))
            try? await Task.sleep(for: .milliseconds(Essais.actifs ? 0 : 250))
            guard let self, !Task.isCancelled, self.partie == g else { return }
            self.reflechit = false
            guard let e = r?.premiere, let d = r?.meilleur ?? e.coups.first else { self.issue = .rate(String(localized: "Stockfish n'a pas répondu. Recommence.")); return }
            // Gain laissé échapper : inutile de continuer longtemps, on le dit tout de suite.
            if self.objectif != .nulle, e.evaluation.centipions > -60, e.evaluation.mat == nil {
                self.issue = .rate(String(localized: "Le gain s'est échappé : la position est devenue nulle. Reprends et compare les coups.")); return
            }
            if self.objectif == .nulle, let m = e.evaluation.mat, m > 0 { self.issue = .rate(String(localized: "Cette fois, l'adversaire gagne : il a un mat forcé en \(m) coups.")); return }
            Retours.commun.jouer(d, dans: self.partie.position)
            self.partie.jouer(d)
            _ = self.juger()
        }
    }
    /// Vrai si le défi est terminé.
    private func juger() -> Bool {
        let p = partie.position
        if p.estMat { issue = p.trait == camp ? .rate(String(localized: "Tu es mat.")) : .reussi; return true }
        let nulle = partie.finAutomatique != nil || partie.nulleReclamable != nil
        switch objectif {
        case .nulle: if nulle || coupsJoues >= coupsMax && p.trait == camp { issue = .reussi; return true }
        case .promotion:
            if let c = partie.coups.last, c.promotion != nil, p.trait != camp {
                // La dame doit survivre à la réponse immédiate.
                if p.attaquants(de: c.arrivee, par: p.trait) == 0 || p.attaquants(de: c.arrivee, par: camp) != 0 { issue = .reussi; return true }
            }
        case .mat, .gain: break
        }
        if nulle { issue = .rate(p.estPat ? String(localized: "Pat ! La partie est nulle : laisse toujours une case au roi adverse.") : String(localized: "La partie est nulle.")); return true }
        if coupsJoues >= coupsMax, p.trait == camp {
            if objectif == .gain { issue = .reussi } else { issue = .rate(String(localized: "Les \(coupsMax) coups sont écoulés. Cherche plus direct.")) }
            return true
        }
        return false
    }
    func demanderIndice() {
        guard issue == nil, !reflechit, partie.position.trait == camp else { return }
        aidee = true
        if indice != nil { aide = min(3, aide + 1); return }
        let g = partie
        Task {
            guard let r = try? await Regie.commune.evaluer(g, limite: .noeuds(300_000)), partie == g, let c = r.meilleur ?? r.premiere?.coups.first else { return }
            var p = g.position, l: [String] = []
            for x in (r.premiere?.coups ?? [c]).prefix(5) { guard p.estLegal(x) else { break }; l.append(noter(x, dans: p)); p = p.apres(x) }
            indice = c; suite = l.joined(separator: " "); aide = 1
        }
    }
}

struct DefiEtat: View {
    var d: DefiMoteur
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Pastille(texte: "\(d.objectif.texte)", symbole: "target")
                Pastille(texte: "Coup \(d.coupsJoues) sur \(d.coupsMax)", couleur: Palette.encreDouce)
                if d.reflechit { ProgressView().controlSize(.small) }
            }
            switch d.issue {
            case .reussi: Bulle(texte: Text("Objectif atteint !"), ton: .juste)
            case .rate(let t):
                Bulle(texte: Text(verbatim: t), ton: .faux)
                Button("Recommencer") { d.recommencer() }.buttonStyle(.principal)
            case nil:
                switch d.aide {
                case 1: Bulle(texte: Text("Regarde la pièce entourée."), ton: .attention)
                case 2: Bulle(texte: Text("La flèche montre le meilleur coup."), ton: .attention)
                case 3...: Bulle(texte: Text("Suite prévue par Stockfish : \(d.suite ?? "")"), ton: .attention)
                default: EmptyView()
                }
            }
        }
    }
}

struct FinalesVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let familles = Contenus.finales.reduce(into: [String]()) { if !$0.contains($1.famille) { $0.append($1.famille) } }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Joue chaque finale contre Stockfish jusqu'au bout. Trois réussites d'affilée sans aide : elle est maîtrisée.").foregroundStyle(Palette.encreDouce)
                ForEach(familles, id: \.self) { f in
                    TitreSection("\(f)")
                    ForEach(Contenus.finales.filter { $0.famille == f }) { x in
                        let e = Magasin.commun.finales[x.id]
                        Button { nav.apprendre.append(.finale(x.id)) } label: {
                            HStack(spacing: 14) {
                                MiniEchiquier(position: x.position, orientation: x.position.trait).frame(width: 74)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: x.nom).font(.headline).foregroundStyle(Palette.encre)
                                    Text(verbatim: x.but).font(.footnote).foregroundStyle(Palette.encreDouce)
                                    if let e {
                                        if e.estMaitrisee { Pastille(texte: "Maîtrisée", symbole: "checkmark.seal", couleur: Palette.fougere) }
                                        else { Pastille(texte: e.reussites > 0 ? "Réussie \(e.reussites) fois" : "À retravailler", symbole: e.reussites > 0 ? "checkmark" : "arrow.clockwise", couleur: e.reussites > 0 ? Palette.fougere : Palette.curcuma) }
                                    }
                                }.multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(10).background(Palette.carte, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.trait) }
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("finale-\(x.id)")
                    }
                }
            }
            .padding(16)
        }
        .fondIle().navigationTitle("Finales").navigationBarTitleDisplayMode(.inline)
    }
}

struct FinaleVue: View {
    let finale: Finale
    var surFin: (() -> Void)?
    @Environment(Navigateur.self) private var nav
    @State private var defi: DefiMoteur?
    @State private var cherche = false
    @State private var avis: String?
    var body: some View {
        EcranEchiquier(espace: 10) {
            if let d = defi {
                EchiquierVue(position: d.partie.position, orientation: d.camp, dernierCoup: d.partie.coups.last, fleches: d.aide >= 2 ? d.indice.map { [Fleche($0)] } ?? [] : [], marques: d.aide == 1 ? d.indice.map { [$0.depart: .attention] } ?? [:] : [:], camps: d.camps, surCoup: { d.jouer($0) }).cadreEchiquier()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(verbatim: finale.but).font(.headline)
                        DefiEtat(d: d)
                        if d.issue == nil {
                            HStack {
                                Button(d.aide == 0 ? "Indice" : "Plus d'aide") { d.demanderIndice() }.buttonStyle(.secondaire).disabled(d.aide >= 3).accessibilityIdentifier("indice-finale")
                                Button("Recommencer") { d.recommencer() }.buttonStyle(.secondaire)
                            }
                        }
                        if let e = Magasin.commun.finales[finale.id] {
                            if e.estMaitrisee { Pastille(texte: "Maîtrisée", symbole: "checkmark.seal", couleur: Palette.fougere) }
                            else { Text("Réussites d'affilée sans aide : \(e.suite ?? 0) sur 3").font(.subheadline).foregroundStyle(Palette.encreDouce) }
                        }
                        varier(d)
                        if let surFin, d.issue != nil { Button("Continuer la séance") { surFin() }.buttonStyle(.principal) }
                        Carte {
                            TitreSection("Méthode")
                            ForEach(Array(finale.methode.enumerated()), id: \.offset) { i, t in
                                HStack(alignment: .firstTextBaseline) { Text(verbatim: "\(i + 1).").bold().foregroundStyle(Palette.lagon); Text(verbatim: t) }
                            }
                            if let l = finale.lecon, let c = Contenus.lecon(l), surFin == nil { Button("Voir la leçon « \(c.titre) »") { nav.ouvrir(.lecon(l)) } }
                        }
                    }
                    .padding(.horizontal, 12).padding(.bottom, 16)
                }
            }
        }
        .fondIle().compterLeTemps().navigationTitle(finale.nom).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onAppear { if defi == nil { defi = DefiMoteur(finale.position, objectif: finale.objectif, coupsMax: finale.coupsMax) } }
        .onDisappear { defi?.arreter() }
        .onChange(of: defi?.issue) { _, i in
            guard let i else { return }
            Magasin.commun.noter(finale: finale.id, reussie: i == .reussi, aidee: defi?.aidee == true)
            Retours.commun.jouer(i == .reussi ? .victoire : .faux)
            Badges.verifier()
        }
    }
    /// Même but, autre position : de quoi apprendre la méthode plutôt que les coups.
    private func varier(_ d: DefiMoteur) -> some View {
        Carte {
            TitreSection("Varier la position")
            HStack {
                Button("Autre position") { autrePosition(d) }.buttonStyle(.secondaire).disabled(cherche).accessibilityIdentifier("autre-position")
                Button("Autre couleur") { avis = nil; installer(VariantesFinale.autreCouleur(d.depart)) }.buttonStyle(.secondaire).disabled(cherche).accessibilityIdentifier("autre-couleur")
            }
            if cherche { HStack { ProgressView().controlSize(.small); Text("Stockfish vérifie que le but reste possible.").font(.footnote).foregroundStyle(Palette.encreDouce) } }
            if let avis { Text(verbatim: avis).font(.footnote).foregroundStyle(Palette.encreDouce) }
        }
    }
    private func installer(_ p: Position) {
        defi?.arreter()
        defi = DefiMoteur(p, objectif: finale.objectif, coupsMax: finale.coupsMax)
    }
    private func autrePosition(_ d: DefiMoteur) {
        avis = nil
        // Une nulle tient souvent à une seule case : la position est retournée, jamais remplacée.
        guard finale.objectif != .nulle else { installer(VariantesFinale.symetrique(d.depart)); avis = String(localized: "Position retournée : le résultat est le même."); return }
        let base = d.camp == finale.position.trait ? finale.position : VariantesFinale.autreCouleur(finale.position)
        cherche = true
        Task {
            defer { cherche = false }
            var g = SystemRandomNumberGenerator()
            for _ in 0..<8 {
                guard defi === d, let p = VariantesFinale.aleatoire(base, &g) else { break }
                guard let e = try? await Regie.commune.evaluer(Partie(depart: p), limite: .noeuds(400_000)).premiere?.evaluation else { continue }
                guard defi === d else { return }
                if e.mat.map({ $0 > 0 }) ?? (e.centipions >= 500) { installer(p); return }
            }
            guard defi === d else { return }
            installer(VariantesFinale.symetrique(d.depart)); avis = String(localized: "Position retournée : le résultat est le même.")
        }
    }
}
