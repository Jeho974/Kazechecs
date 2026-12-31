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
    private var tache: Task<Void, Never>?

    init(_ p: Position, objectif: Exercice.Objectif, coupsMax: Int) {
        depart = p; self.objectif = objectif; self.coupsMax = coupsMax; partie = Partie(depart: p)
    }
    var camp: Couleur { depart.trait }
    var coupsJoues: Int { (partie.coups.count + 1) / 2 }
    var camps: Set<Couleur> { issue == nil && !reflechit && partie.position.trait == camp ? [camp] : [] }

    func recommencer() { arreter(); partie = Partie(depart: depart); issue = nil; indice = nil }
    func arreter() { tache?.cancel(); reflechit = false }

    func jouer(_ c: Coup) {
        guard issue == nil, partie.position.trait == camp else { return }
        let p = partie.position
        guard partie.jouer(c) else { return }
        indice = nil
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
        guard issue == nil, !reflechit else { return }
        let g = partie
        Task { if let c = try? await Regie.commune.evaluer(g, limite: .noeuds(300_000)).meilleur, partie == g { indice = c } }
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
            case nil: EmptyView()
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
                Text("Joue chaque finale contre Stockfish jusqu'au bout.").foregroundStyle(Palette.encreDouce)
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
                                    if let e { Pastille(texte: e.reussites > 0 ? "Réussie \(e.reussites) fois" : "À retravailler", symbole: e.reussites > 0 ? "checkmark" : "arrow.clockwise", couleur: e.reussites > 0 ? Palette.fougere : Palette.curcuma) }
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
    var body: some View {
        VStack(spacing: 10) {
            if let d = defi {
                EchiquierVue(position: d.partie.position, orientation: d.camp, dernierCoup: d.partie.coups.last, fleches: d.indice.map { [Fleche($0)] } ?? [], camps: d.camps, surCoup: { d.jouer($0) }).cadreEchiquier()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(verbatim: finale.but).font(.headline)
                        DefiEtat(d: d)
                        if d.issue == nil {
                            HStack {
                                Button("Indice") { d.demanderIndice() }.buttonStyle(.secondaire)
                                Button("Recommencer") { d.recommencer() }.buttonStyle(.secondaire)
                            }
                        }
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
            Magasin.commun.noter(finale: finale.id, reussie: i == .reussi)
            Retours.commun.jouer(i == .reussi ? .victoire : .faux)
            Badges.verifier()
        }
    }
}
