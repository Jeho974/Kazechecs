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
                    }.buttonStyle(.plain)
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
    var body: some View {
        let g = p.partie
        VStack(spacing: 8) {
            EchiquierVue(position: g.positions[rang], dernierCoup: rang > 0 ? g.coups[rang - 1] : nil).cadreEchiquier()
            RubanCoups(partie: g, indice: rang, teinte: { p.note($0 + 1) == nil ? nil : Palette.curcuma }) { rang = $0 }
            Navigation(indice: $rang, total: g.coups.count)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if rang == 0 {
                        Text(verbatim: "\(p.blancs) – \(p.noirs), \(p.lieu), \(p.annee)").font(.subheadline).foregroundStyle(Palette.encreDouce)
                        Text(verbatim: p.presentation)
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
        .fondIle().navigationTitle(p.titre).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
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
