import Contenus
import ReglesEchecs
import SwiftUI

// MARK: Parties célèbres

struct CelebresVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(Contenus.celebres.sorted { $0.annee < $1.annee }) { p in
                    Button { nav.apprendre.append(.celebre(p.id)) } label: {
                        Carte {
                            HStack { Text(verbatim: p.titre).font(.title3.bold()).fontDesign(.serif).foregroundStyle(Palette.encre); Spacer(); Text(verbatim: "\(p.annee)").foregroundStyle(Palette.encreDouce) }
                            Text(verbatim: "\(p.blancs) – \(p.noirs)").font(.subheadline)
                            Pastille(texte: "\(p.theme)", couleur: Palette.curcuma)
                        }.multilineTextAlignment(.leading)
                    }.buttonStyle(.plain).accessibilityIdentifier("celebre-\(p.id)")
                }
            }.padding(16)
        }
        .fondIle().navigationTitle("Parties célèbres").navigationBarTitleDisplayMode(.inline)
    }
}

struct CelebreVue: View {
    let p: PartieCelebre
    @Environment(Navigateur.self) private var nav
    @State private var rang = 0
    @State private var ouverture: String?
    var body: some View {
        let g = p.partie
        EcranEchiquier(espace: 8) {
            EchiquierVue(position: g.positions[rang], dernierCoup: rang > 0 ? g.coups[rang - 1] : nil).cadreEchiquier()
            RubanCoups(partie: g, indice: rang, teinte: { p.note($0 + 1) == nil ? nil : Palette.curcuma }) { rang = $0 }
            Navigation(indice: $rang, total: g.coups.count)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if rang == 0 {
                        Text(verbatim: "\(p.blancs) – \(p.noirs), \(p.lieu), \(p.annee)").font(.subheadline).foregroundStyle(Palette.encreDouce)
                        if let ouverture { Text("Ouverture : \(ouverture)").font(.subheadline).foregroundStyle(Palette.encreDouce) }
                        Text(verbatim: p.presentation)
                        Button("Trouve le coup : \(p.trouver.count) positions") { nav.apprendre.append(.trouver(p.id)) }.buttonStyle(.principal).accessibilityIdentifier("trouve-le-coup")
                    }
                    if let t = p.note(rang) { Bulle(texte: Text(verbatim: t)) }
                    if let s = (rang + 1...max(rang + 1, g.coups.count)).first(where: { p.note($0) != nil }) { Button("Prochain commentaire") { rang = s }.buttonStyle(.secondaire) }
                    if rang == g.coups.count {
                        Text(p.resultat == "1-0" ? "Les Blancs gagnent." : p.resultat == "0-1" ? "Les Noirs gagnent." : "Partie nulle.").font(.headline)
                        var a: ArbrePartie { var a = ArbrePartie(g); a.entetes = ["White": p.blancs, "Black": p.noirs, "Event": p.titre, "Site": p.lieu, "Date": "\(p.annee).??.??"]; return a }
                        Button("Explorer avec Stockfish") { nav.ouvrir(.pgn(a.pgn())) }.buttonStyle(.secondaire)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.bottom, 16)
            }
        }
        .fondIle().compterLeTemps().navigationTitle(p.titre).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .task { ouverture = (try? await Bases.ouvertures?.reconnaitre(g))?.ouverture.nom }
    }
}

/// Rejoue la partie et s'arrête aux moments forts : à toi de trouver le coup du vainqueur.
struct TrouverVue: View {
    let p: PartieCelebre
    @Environment(\.dismiss) private var fermer
    /// Rang de la question en cours dans `p.trouver`.
    @State private var question = 0
    @State private var rang = 0
    @State private var justes = 0
    @State private var faute = false
    @State private var trouve = false
    @State private var fleche: Coup?
    @State private var message: String?
    private var fini: Bool { question >= p.trouver.count }

    var body: some View {
        let g = p.partie, camp: Couleur = p.resultat == "0-1" ? .noir : .blanc, attendu = fini ? g.coups.count : p.trouver[question] - 1, pret = rang == attendu && !trouve && !fini
        EcranEchiquier(espace: 10) {
            EchiquierVue(position: g.positions[rang], orientation: camp, dernierCoup: rang > 0 ? g.coups[rang - 1] : nil, fleches: fleche.map { [Fleche($0)] } ?? [], camps: pret ? [camp] : [], surCoup: jouer).cadreEchiquier()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    BarreProgression(valeur: Double(question) / Double(max(1, p.trouver.count)))
                    if fini {
                        Text("Partie terminée").font(.title2.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                        Text("Du premier coup : \(justes) sur \(p.trouver.count).").accessibilityIdentifier("bilan-trouver")
                        Button("Recommencer") { question = 0; rang = 0; justes = 0; faute = false; trouve = false; message = nil }.buttonStyle(.secondaire)
                        Button("Retour à la partie") { fermer() }.buttonStyle(.principal)
                    } else {
                        Text("Position \(question + 1) sur \(p.trouver.count)").font(.caption.bold()).foregroundStyle(Palette.encreDouce)
                        Text(pret || trouve ? (camp == .blanc ? "Les Blancs jouent et prennent l'avantage. Quel est le coup ?" : "Les Noirs jouent et prennent l'avantage. Quel est le coup ?") : "La partie avance jusqu'à la prochaine question…").font(.headline)
                        if let message { Bulle(texte: Text(verbatim: message), ton: .faux) }
                        if trouve {
                            Bulle(texte: Text("\(p.resultat == "0-1" ? p.noirs : p.blancs) a joué \(noter(g.coups[attendu], dans: g.positions[attendu]))."), ton: .juste)
                            if let t = p.note(rang) { Bulle(texte: Text(verbatim: t)) }
                            Button("Suivant") { question += 1; trouve = false; faute = false }.buttonStyle(.principal).accessibilityIdentifier("suivant")
                        } else { Button("Montrer le coup") { faute = true; fleche = g.coups[attendu] }.buttonStyle(.secondaire).disabled(!pret) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.bottom, 16)
            }
        }
        .fondIle().compterLeTemps().navigationTitle(p.titre).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .task(id: question) { await avancer() }
    }
    /// Déroule la partie jusqu'à la position à résoudre.
    private func avancer() async {
        let g = p.partie, but = fini ? g.coups.count : p.trouver[question] - 1
        if but < rang { rang = 0 }
        let pas = Essais.actifs ? 10 : max(60, min(350, 4000 / max(1, but - rang)))
        while rang < but, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(pas))
            if Task.isCancelled { return }
            rang += 1
        }
    }
    private func jouer(_ c: Coup) {
        let g = p.partie
        guard !trouve, g.positions[rang].estLegal(c) else { return }
        if c == g.coups[rang] {
            Retours.commun.jouer(c, dans: g.positions[rang])
            if !faute { justes += 1 }
            fleche = nil; message = nil; rang += 1; trouve = true
        } else {
            faute = true
            Retours.commun.jouer(.faux)
            message = String(localized: "\(noter(c, dans: g.positions[rang])) est moins fort. Essaie encore.")
        }
    }
}

// MARK: Glossaire

struct GlossaireVue: View {
    @State var recherche: String
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let l = Contenus.glossaire.filter { recherche.isEmpty || $0.terme.localizedStandardContains(recherche) || $0.definition.localizedStandardContains(recherche) }
            .sorted { $0.terme.localizedStandardCompare($1.terme) == .orderedAscending }
        List(l) { t in
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: t.terme).font(.headline).foregroundStyle(Palette.lagon)
                Text(verbatim: t.definition)
                ForEach(t.lecons.compactMap { Contenus.lecon($0) }) { c in
                    Button { nav.apprendre.append(.lecon(c.id)) } label: { Label("Leçon : \(c.titre)", systemImage: "graduationcap").font(.footnote) }.buttonStyle(.borderless)
                }
            }
            .listRowBackground(Palette.carte)
        }
        .overlay { if l.isEmpty { ContentUnavailableView.search(text: recherche) } }
        .scrollContentBackground(.hidden).fondIle()
        .searchable(text: $recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher un terme")
        .navigationTitle("Glossaire").navigationBarTitleDisplayMode(.inline)
    }
}
