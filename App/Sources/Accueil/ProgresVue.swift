import Charts
import Coach
import Contenus
import Progression
import ReglesEchecs
import SwiftUI

struct ProgresVue: View {
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav
    @State private var choisi: Date?
    var body: some View {
        let m = Magasin.commun, d = Profil.commun.d
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Carte {
                        HStack {
                            niveau("Puzzles", d.puzzles)
                            Divider()
                            niveau("Parties", d.jeu)
                            Divider()
                            VStack { Text(verbatim: "\(m.serie)").font(.title.bold()).fontDesign(.serif); Text("Série (jours)").font(.caption).foregroundStyle(Palette.encreDouce) }.frame(maxWidth: .infinity)
                        }
                        Text("Échelles internes à l'app : elles mesurent tes progrès, pas un Elo officiel.").font(.caption).foregroundStyle(Palette.encreDouce)
                    }
                    Button { fermer(); nav.ouvrir(.profil) } label: { Carte { LigneAcces(symbole: "person.text.rectangle", titre: Text("Mon profil"), detail: Text("Dix-sept compétences, tes priorités")) } }.buttonStyle(.plain)
                    Carte {
                        NavigationLink { StatistiquesVue() } label: { LigneAcces(symbole: "chart.pie", titre: Text("Statistiques"), detail: Text("Résultats, précision, erreurs, ouvertures")) }.accessibilityIdentifier("statistiques")
                        Divider()
                        NavigationLink { RapportVue(decalage: 0) { fermer(); nav.ouvrir($0) } } label: { LigneAcces(symbole: "doc.text", titre: Text("Rapport de la semaine"), detail: Text("Bilan, objectif et programme, en PDF si tu veux")) }.accessibilityIdentifier("rapport")
                    }.buttonStyle(.plain)
                    evolution
                    activite
                    themes
                    badges
                }
                .padding(16)
            }
            .fondIle().navigationTitle("Progrès").navigationBarTitleDisplayMode(.inline).toolbar { Button("Fermer") { fermer() } }
        }
    }
    private func niveau(_ t: LocalizedStringKey, _ g: Glicko2) -> some View {
        VStack {
            Text(verbatim: "\(Int(g.classement.rounded()))").font(.title.bold()).fontDesign(.serif)
            Text(t).font(.caption).foregroundStyle(Palette.encreDouce)
            if g.estProvisoire { Text("provisoire").font(.caption2).foregroundStyle(Palette.curcuma) }
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }

    // MARK: Graphiques

    private struct Point: Identifiable { var id: Date { jour }; var jour: Date; var valeur: Double }
    @ViewBuilder private var evolution: some View {
        let l = Dictionary(grouping: Magasin.commun.puzzles.filter { $0.classementApres != nil }) { Calendar.current.startOfDay(for: $0.date) }
            .map { Point(jour: $0.key, valeur: $0.value.last!.classementApres!) }.sorted { $0.jour < $1.jour }.suffix(90)
        if l.count >= 2 {
            let sel = choisi.flatMap { c in l.min { abs($0.jour.timeIntervalSince(c)) < abs($1.jour.timeIntervalSince(c)) } }
            Carte {
                TitreSection("Niveau en puzzles")
                Chart {
                    ForEach(l) { LineMark(x: .value("Jour", $0.jour), y: .value("Niveau", $0.valeur)).foregroundStyle(Palette.lagon).lineStyle(.init(lineWidth: 2)) }
                    if let s = sel ?? l.last { PointMark(x: .value("Jour", s.jour), y: .value("Niveau", s.valeur)).foregroundStyle(Palette.lagon).symbolSize(80)
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { Text(verbatim: "\(Int(s.valeur.rounded()))").font(.caption.bold()).foregroundStyle(Palette.encre) } }
                }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.twoDigits), collisionResolution: .greedy) } }
                .chartYScale(domain: .automatic(includesZero: false)).chartXSelection(value: $choisi).frame(height: 170)
            }
        }
    }
    private var activite: some View {
        let auj = Calendar.current.startOfDay(for: .now)
        let l = (0..<14).reversed().map { i -> Point in
            let j = Calendar.current.date(byAdding: .day, value: -i, to: auj)!
            return Point(jour: j, valeur: Double(Magasin.commun.jours[j.numeroDeJour]?.puzzles ?? 0))
        }
        return Carte {
            TitreSection("Puzzles des 14 derniers jours")
            if l.allSatisfy({ $0.valeur == 0 }) { Text("Rien pour l'instant. Un puzzle suffit pour lancer la série.").foregroundStyle(Palette.encreDouce) }
            else {
                Chart(l) { p in
                    BarMark(x: .value("Jour", p.jour, unit: .day), y: .value("Puzzles", p.valeur), width: .fixed(14)).foregroundStyle(Palette.lagon).clipShape(.rect(topLeadingRadius: 4, topTrailingRadius: 4))
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: 4)) { AxisValueLabel(format: .dateTime.day().month(.twoDigits)) } }
                .frame(height: 140)
            }
        }
    }
    @ViewBuilder private var themes: some View {
        let l = Magasin.commun.bilansThemes.filter { $0.total >= 4 && ThemesPuzzles.noms[$0.theme] != nil }.sorted { $0.taux < $1.taux }
        Carte {
            TitreSection("Par thème")
            if l.isEmpty { Text("Résous quelques puzzles pour voir tes points forts et tes points faibles.").foregroundStyle(Palette.encreDouce) }
            ForEach(l.prefix(8), id: \.theme) { b in barre(ThemesPuzzles.noms[b.theme] ?? "", Double(b.reussis) / Double(b.total), "\(b.reussis)/\(b.total)") }
            if l.count > 8 { Text("Les huit thèmes à travailler en priorité, parmi tes 300 derniers puzzles.").font(.caption).foregroundStyle(Palette.encreDouce) }
        }
    }
    private func barre(_ t: String, _ v: Double, _ n: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text(verbatim: t).font(.subheadline); Spacer(); Text(verbatim: "\(Int((v * 100).rounded())) % · \(n)").font(.caption.monospacedDigit()).foregroundStyle(Palette.encreDouce) }
            BarreProgression(valeur: v)
        }.accessibilityElement(children: .combine)
    }
    private var badges: some View {
        Carte {
            TitreSection("Badges")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], spacing: 14) {
                ForEach(Badges.tous) { b in
                    let ok = Profil.commun.d.badges[b.id] != nil
                    VStack(spacing: 5) {
                        Image(systemName: ok ? b.symbole : "lock").font(.title2).foregroundStyle(ok ? Palette.curcuma : Palette.encreDouce).frame(width: 54, height: 54).background((ok ? Palette.curcuma : Palette.encreDouce).opacity(0.13), in: .circle)
                        Text(b.nom).font(.caption.bold()); Text(b.detail).font(.caption2).foregroundStyle(Palette.encreDouce)
                    }.multilineTextAlignment(.center).accessibilityElement(children: .combine).accessibilityValue(ok ? "Obtenu" : "À obtenir")
                }
            }
        }
    }
}
