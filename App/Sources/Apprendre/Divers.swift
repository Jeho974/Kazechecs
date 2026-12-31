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
            EchiquierVue(position: g.positions[rang], dernierCoup: rang > 0 ? g.coups[rang - 1] : nil).padding(.horizontal, 4)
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

// MARK: Test de placement

/// Trois exercices par niveau ; on s'arrête dès qu'un niveau n'est pas acquis.
struct PlacementVue: View {
    var surFin: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @State private var commence = false
    @State private var niveau = NiveauParcours.decouverte
    @State private var file: [Exercice] = []
    @State private var rang = 0
    @State private var justes = 0
    @State private var resultat: NiveauParcours?

    var body: some View {
        Group {
            if let r = resultat { fin(r) }
            else if commence, rang < file.count {
                VStack(spacing: 6) {
                    Text("Niveau \(niveau.nom)").font(.subheadline).foregroundStyle(Palette.encreDouce)
                    ExerciceVue(exercice: file[rang], numero: rang + 1, total: file.count) { ok in noter(ok) }.id("\(niveau.rawValue)-\(rang)")
                }
            } else {
                ScrollView {
                    Carte {
                        TitreSection("Test de placement")
                        Text("Quelques exercices de plus en plus difficiles. Le test s'arrête quand ça devient trop dur, et ouvre le niveau qui te convient.")
                        Text("Réponds du premier coup : seul le premier essai compte.").foregroundStyle(Palette.encreDouce)
                        Button("Commencer") { preparer(.decouverte); commence = true }.buttonStyle(.principal)
                    }.padding(16)
                }
            }
        }
        .fondIle().navigationTitle("Placement").navigationBarTitleDisplayMode(.inline)
    }
    private func preparer(_ n: NiveauParcours) {
        niveau = n; rang = 0; justes = 0
        // Exercices de leçons différentes, au résultat vérifiable d'un coup d'œil.
        file = Contenus.lecons(n).shuffled().prefix(3).compactMap { $0.exercices.filter { $0.type == .coup || $0.type == .qcm }.randomElement() }
    }
    private func noter(_ ok: Bool) {
        if ok { justes += 1 }
        rang += 1
        guard rang >= file.count else { return }
        if justes >= 2, let n = NiveauParcours(rawValue: niveau.rawValue + 1) { preparer(n) }
        else {
            Profil.commun.d.niveauOuvert = max(Profil.commun.d.niveauOuvert, niveau.rawValue)
            resultat = niveau
            Retours.commun.jouer(.victoire)
        }
    }
    private func fin(_ r: NiveauParcours) -> some View {
        ScrollView {
            Carte {
                Text("Ton niveau : \(r.nom)").font(.title.bold()).fontDesign(.serif)
                Text(verbatim: r.resume)
                Text("Les niveaux précédents restent ouverts si tu veux combler une lacune.").foregroundStyle(Palette.encreDouce)
                Button("Continuer") { if let surFin { surFin() } else { fermer() } }.buttonStyle(.principal)
            }.padding(16)
        }
    }
}
