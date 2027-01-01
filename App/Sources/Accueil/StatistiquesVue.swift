import Charts
import Coach
import Moteurs
import ReglesEchecs
import SwiftUI

nonisolated extension PartieComptee {
    /// `nil` si le joueur n'a pas de camp : partie à deux, ou importée sans lui.
    init?(_ p: PartieJouee) {
        guard let camp = p.camp else { return nil }
        let u = p.coups.split(separator: " "), trait = p.partie(premier: camp)
        let t = p.temps.map { t in t.indices.filter { $0 % 2 == trait }.map { t[$0] } } ?? []
        let c = p.bilan.map { b in
            b.coups.filter { b.couleur($0) == camp }.compactMap { x -> CoupCompte? in
                guard u.indices.contains(x.indice), let a = Case(String(u[x.indice].dropFirst(2).prefix(2))) else { return nil }
                return CoupCompte(phase: x.phase, qualite: x.qualite, perte: x.perte, arrivee: a)
            }
        }
        let adverse = camp == .blanc ? p.noirs : p.blancs
        self.init(id: p.id, date: p.date, camp: camp, score: p.score, adversaire: adverse, cadence: Cadence.Categorie(rawValue: p.categorie)?.nom ?? String(localized: "Sans pendule"),
                  ouverture: p.ouverture.map { String($0.split(separator: ":")[0]).trimmingCharacters(in: .whitespaces) }, tempsParCoup: t.isEmpty ? nil : t.reduce(0, +) / Double(t.count), precision: p.bilan?.precision(camp), coups: c)
    }
}
nonisolated private extension PartieJouee {
    /// Rang, 0 ou 1, du premier coup de ce camp.
    func partie(premier c: Couleur) -> Int {
        let blancs = fen.map { $0.split(separator: " ").dropFirst().first != "b" } ?? true
        return (c == .blanc) == blancs ? 0 : 1
    }
}
enum Comptes {
    @concurrent static func parties(_ l: [PartieJouee]) async -> [PartieComptee] { l.compactMap { PartieComptee($0) } }
}

/// Tableau de bord : tout vient des parties, puzzles et séances enregistrés.
struct StatistiquesVue: View {
    private enum Choix: Hashable { case periode(PeriodeStat), perso }
    @State private var choix = Choix.periode(.jours(30))
    @State private var debut = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    @State private var fin = Date.now
    @State private var parties: [PartieComptee]?
    @State private var axe = AxeStat.ouverture
    @State private var carte = Statistiques.Carte.coups
    @State private var choisie: Date?
    @Environment(\.dynamicTypeSize) private var taille

    private var periode: PeriodeStat { if case .periode(let p) = choix { p } else { .perso(debut, fin) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                filtre
                if let parties {
                    let s = Statistiques(parties, periode: periode)
                    let i = periode.intervalle()
                    resume(s)
                    NiveauPeriode(intervalle: i)
                    if s.parties.isEmpty { Carte { Text("Aucune partie sur cette période.").foregroundStyle(Palette.encreDouce) } }
                    else { resultats(s); precision(s); fautes(s); evolution(s); phases(s); cases(s) }
                    ActivitePeriode(intervalle: i)
                    CompetencesGraphique()
                } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
            }.padding(16)
        }
        .fondIle().navigationTitle("Statistiques").navigationBarTitleDisplayMode(.inline)
        .task(id: SuiviJoueur.commun.signature) { parties = await Comptes.parties(Magasin.commun.parties); await SuiviJoueur.commun.actualiser() }
    }

    private var filtre: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Période").font(.headline); Spacer()
                Picker("Période", selection: $choix) {
                    ForEach(PeriodeStat.proposees, id: \.self) { Text($0.nom).tag(Choix.periode($0)) }
                    Text("Personnalisée").tag(Choix.perso)
                }.pickerStyle(.menu).labelsHidden().accessibilityIdentifier("periode")
            }
            if choix == .perso {
                DatePicker("Du", selection: $debut, in: ...fin, displayedComponents: .date)
                DatePicker("Au", selection: $fin, in: debut...Date.now, displayedComponents: .date)
            }
        }
    }

    // MARK: Résumé

    private func resume(_ s: Statistiques) -> some View {
        let i = periode.intervalle(), m = Magasin.commun
        let jours = m.jours.values.filter { i.contains($0.date) }, puzzles = m.puzzles.filter { i.contains($0.date) }, lecons = m.lecons.values.count { i.contains($0.date) }
        let minutes = jours.reduce(0) { $0 + $1.minutes }
        return Carte {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: taille.isAccessibilitySize ? 240 : 100), spacing: 14, alignment: .topLeading)], alignment: .leading, spacing: 16) {
                valeur("\(s.total.parties)", "parties")
                valeur(s.total.precision.map { "\(Int($0.rounded())) %" }, "précision")
                valeur(s.erreursParPartie.map(Self.decimal), "erreurs par partie")
                valeur(s.analysees.isEmpty ? nil : "\(s.nombre(.gaffe))", "gaffes")
                valeur(s.tempsParCoup.map { "\(Self.decimal($0)) s" }, "par coup")
                valeur(Self.duree(minutes), "d'entraînement")
                valeur(puzzles.isEmpty ? "0" : "\(puzzles.count { $0.reussi })/\(puzzles.count)", "puzzles réussis")
                valeur("\(lecons)", "leçons")
            }
            if s.parties.count > s.analysees.count { Text("Précision et erreurs : \(s.analysees.count) parties analysées sur \(s.parties.count).").font(.caption).foregroundStyle(Palette.encreDouce) }
            if (1..<Statistiques.minimumParties).contains(s.total.parties) { Avertissement(texte: Text("Peu de parties : ces chiffres peuvent changer vite.")) }
        }
    }
    private func valeur(_ v: String?, _ t: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: v ?? "–").font(.title2.bold().monospacedDigit()).fontDesign(.serif).foregroundStyle(Palette.encre)
            Text(t).font(.caption).foregroundStyle(Palette.encreDouce)
        }.accessibilityElement(children: .combine)
    }
    static func decimal(_ x: Double) -> String { x.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "fr"))) }
    static func duree(_ m: Double) -> String { let n = Int(m.rounded()); return n < 60 ? "\(n) min" : "\(n / 60) h \(n % 60 < 10 ? "0" : "")\(n % 60)" }

    // MARK: Parties

    private func resultats(_ s: Statistiques) -> some View {
        Carte {
            TitreSection("Résultats")
            BarreResultats(r: s.total)
            Divider()
            Picker("Comparer", selection: $axe) { Text("Ouverture").tag(AxeStat.ouverture); Text("Couleur").tag(AxeStat.couleur); Text("Cadence").tag(AxeStat.cadence); Text("Adversaire").tag(AxeStat.adversaire) }
                .pickerStyle(.menu).labelsHidden().accessibilityIdentifier("axe")
            let g = s.groupes(axe)
            if g.isEmpty { Text("Rien à comparer sur cette période.").font(.subheadline).foregroundStyle(Palette.encreDouce) }
            ForEach(g.prefix(8)) { r in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) { Text(verbatim: r.nom).font(.subheadline.weight(.semibold)); Spacer(); if let p = r.precision { Text("\(Int(p.rounded())) % de précision").font(.caption).foregroundStyle(Palette.encreDouce) } }
                    BarreResultats(r: r, compacte: true)
                }
            }
            if g.count > 8 { Text("Les huit groupes les plus joués.").font(.caption).foregroundStyle(Palette.encreDouce) }
        }
    }
    @ViewBuilder private func precision(_ s: Statistiques) -> some View {
        let l = s.courbePrecision
        if l.count >= 2 {
            let c = choisie.flatMap { d in l.min { abs($0.date.timeIntervalSince(d)) < abs($1.date.timeIntervalSince(d)) } } ?? l.last!
            Carte {
                TitreSection("Précision")
                Text("\(c.date, format: .dateTime.day().month()) : \(Int(c.valeur.rounded())) %, moyenne \(Int(c.moyenne.rounded())) %").font(.subheadline).foregroundStyle(Palette.encreDouce)
                Chart {
                    ForEach(l) { PointMark(x: .value("Jour", $0.date), y: .value("Partie", $0.valeur)).foregroundStyle(Palette.encreDouce.opacity(0.45)).symbolSize(26) }
                    ForEach(l) { LineMark(x: .value("Jour", $0.date), y: .value("Moyenne", $0.moyenne)).foregroundStyle(Palette.lagon).lineStyle(.init(lineWidth: 2)) }
                    PointMark(x: .value("Jour", c.date), y: .value("Moyenne", c.moyenne)).foregroundStyle(Palette.lagon).symbolSize(80)
                }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.twoDigits), collisionResolution: .greedy) } }
                .chartYScale(domain: .automatic(includesZero: false)).chartXSelection(value: $choisie).frame(height: 170)
                Text("Points : tes parties. Ligne : moyenne des cinq dernières.").font(.caption).foregroundStyle(Palette.encreDouce)
            }
        }
    }
    @ViewBuilder private func fautes(_ s: Statistiques) -> some View {
        let l: [(QualiteCoup, Int)] = [.imprecision, .erreur, .gaffe].map { ($0, s.nombre($0)) }
        if !s.analysees.isEmpty {
            Carte {
                TitreSection("Répartition des erreurs")
                Chart(l, id: \.0) { q, n in
                    BarMark(x: .value("Nombre", n), y: .value("Type", q.nom), height: .fixed(18)).foregroundStyle(q == .gaffe ? Palette.letchi : q == .erreur ? Palette.curcuma : Palette.encreDouce).clipShape(.rect(bottomTrailingRadius: 4, topTrailingRadius: 4))
                        .annotation(position: .trailing) { Text(verbatim: "\(n)").font(.caption.bold().monospacedDigit()).foregroundStyle(Palette.encre) }
                }
                .chartXAxis(.hidden).chartYAxis { AxisMarks { AxisValueLabel().font(.subheadline) } }.frame(height: 110)
                let h = SuiviJoueur.commun.habitudes.prefix(3)
                if !h.isEmpty {
                    Text("Les plus coûteuses, sur tes dernières parties").font(.subheadline.weight(.semibold))
                    ForEach(h) { x in HStack { Text(verbatim: x.faiblesse.nom); Spacer(); Text("\(x.parties) parties sur \(x.surParties)").foregroundStyle(Palette.encreDouce) }.font(.subheadline) }
                }
            }
        }
    }
    @ViewBuilder private func evolution(_ s: Statistiques) -> some View {
        let l = s.courbeFautes
        if l.count >= 2 {
            Carte {
                TitreSection("Évolution de tes fautes")
                Chart {
                    ForEach(l) { PointMark(x: .value("Jour", $0.date), y: .value("Partie", $0.valeur)).foregroundStyle(Palette.encreDouce.opacity(0.45)).symbolSize(26) }
                    ForEach(l) { LineMark(x: .value("Jour", $0.date), y: .value("Moyenne", $0.moyenne)).foregroundStyle(Palette.letchi).lineStyle(.init(lineWidth: 2)) }
                }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.twoDigits), collisionResolution: .greedy) } }
                .frame(height: 140).accessibilityLabel("Évolution de tes fautes")
                Text("Erreurs et gaffes pour 40 coups. Plus la ligne descend, mieux c'est.").font(.caption).foregroundStyle(Palette.encreDouce)
                if l.count < Statistiques.minimumParties { Avertissement(texte: Text("Peu de parties : ces chiffres peuvent changer vite.")) }
            }
        }
    }
    @ViewBuilder private func phases(_ s: Statistiques) -> some View {
        let l = s.phases
        if !l.isEmpty {
            Carte {
                TitreSection("Par phase de jeu")
                ForEach(l) { p in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text(verbatim: p.phase.nom).font(.subheadline.weight(.semibold)); Spacer(); Text("\(Int(p.precision.rounded())) %").font(.subheadline.monospacedDigit()) }
                        BarreProgression(valeur: p.precision / 100)
                        Text("\(p.fautes) erreurs ou gaffes en \(p.coups) coups").font(.caption).foregroundStyle(Palette.encreDouce)
                    }.accessibilityElement(children: .combine)
                }
                Text("Précision moyenne de tes coups, hors théorie et coups forcés.").font(.caption).foregroundStyle(Palette.encreDouce)
            }
        }
    }
    @ViewBuilder private func cases(_ s: Statistiques) -> some View {
        if !s.analysees.isEmpty {
            let c = s.cases(carte), t = c.values.reduce(0, +)
            Carte {
                TitreSection("Carte des cases")
                Picker("Carte", selection: $carte) { Text("Mes coups").tag(Statistiques.Carte.coups); Text("Mes erreurs").tag(Statistiques.Carte.fautes) }.pickerStyle(.segmented)
                CarteCases(valeurs: c, couleur: carte == .coups ? Palette.lagon : Palette.letchi)
                Text(carte == .coups ? "Cases où arrivent tes pièces, sur \(t) coups." : "Cases d'arrivée de \(t) erreurs et gaffes.").font(.caption).foregroundStyle(Palette.encreDouce)
            }
        }
    }
}

extension PeriodeStat {
    var nom: LocalizedStringKey {
        switch self { case .aujourdhui: "Aujourd'hui"; case .jours(365): "1 an"; case .jours(let n): "\(n) jours"; case .tout: "Depuis le début"; case .perso: "Personnalisée" }
    }
}

struct Avertissement: View {
    var texte: Text
    var body: some View { Label { texte } icon: { Image(systemName: "exclamationmark.triangle") }.font(.caption).foregroundStyle(Palette.curcuma) }
}

/// Victoires, nulles et défaites, en proportion et en nombre.
struct BarreResultats: View {
    var r: Resultats
    var compacte = false
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { g in
                let l = [(r.gagnees, Palette.fougere), (r.nulles, Palette.encreDouce.opacity(0.5)), (r.perdues, Palette.letchi)].filter { $0.0 > 0 }, w = g.size.width - CGFloat(max(0, l.count - 1)) * 2
                HStack(spacing: 2) { ForEach(l.indices, id: \.self) { i in RoundedRectangle(cornerRadius: 3).fill(l[i].1).frame(width: max(0, w) * CGFloat(l[i].0) / CGFloat(max(1, r.parties))) } }
            }.frame(height: compacte ? 8 : 14)
            Text("\(r.gagnees) gagnées, \(r.nulles) nulles, \(r.perdues) perdues").font(compacte ? .caption : .subheadline).foregroundStyle(compacte ? Palette.encreDouce : Palette.encre)
        }.accessibilityElement(children: .combine)
    }
}

/// Carte thermique : plus la case est foncée, plus elle compte.
struct CarteCases: View {
    var valeurs: [Case: Int]
    var couleur: Color
    var body: some View {
        let max = Double(Swift.max(1, valeurs.values.max() ?? 1))
        VStack(spacing: 2) {
            ForEach((0..<8).reversed(), id: \.self) { r in
                HStack(spacing: 2) {
                    ForEach(0..<8, id: \.self) { c in
                        let n = valeurs[Case(colonne: c, rangee: r)] ?? 0
                        Rectangle().fill(n == 0 ? Palette.encreDouce.opacity(0.10) : couleur.opacity(0.18 + 0.82 * Double(n) / max)).aspectRatio(1, contentMode: .fit)
                            .overlay(alignment: .bottomLeading) { if r == 0 || c == 0 { Text(verbatim: r == 0 && c == 0 ? "a1" : r == 0 ? String("abcdefgh"[c]) : "\(r + 1)").font(.system(size: 9)).foregroundStyle(Double(n) / max > 0.5 ? .white : Palette.encreDouce).padding(2) } }
                    }
                }
            }
        }
        .clipShape(.rect(cornerRadius: 6)).frame(maxWidth: 420)
        .accessibilityElement().accessibilityLabel("Carte des cases").accessibilityValue(Text(verbatim: resume))
    }
    private var resume: String { valeurs.sorted { ($0.value, $1.key.nom) > ($1.value, $0.key.nom) }.prefix(3).map { "\($0.key.nom) : \($0.value)" }.joined(separator: ", ") }
}
private extension String { subscript(i: Int) -> Character { self[index(startIndex, offsetBy: i)] } }

/// Compétences mesurées, de la plus faible à la plus forte.
struct CompetencesGraphique: View {
    var body: some View {
        let s = SuiviJoueur.commun, l = s.competences.filter { $0.score != nil }.sorted { $0.score! < $1.score! }
        if !l.isEmpty {
            Carte {
                TitreSection("Compétences")
                Chart(l) { c in
                    RuleMark(xStart: .value("Zéro", 0), xEnd: .value("Score", c.score!), y: .value("Compétence", c.competence.nom)).foregroundStyle(Palette.lagon.opacity(0.35)).lineStyle(.init(lineWidth: 2))
                    PointMark(x: .value("Score", c.score!), y: .value("Compétence", c.competence.nom)).foregroundStyle(c.confiance < 0.4 ? Palette.encreDouce : Palette.lagon).symbolSize(70)
                        .annotation(position: .trailing) { Text(verbatim: "\(Int(c.score!.rounded()))").font(.caption.monospacedDigit()).foregroundStyle(Palette.encre) }
                }
                .chartXScale(domain: -3...108).chartXAxis(.hidden).chartYAxis { AxisMarks(preset: .aligned, position: .leading) { AxisValueLabel() } }
                .frame(height: CGFloat(l.count) * 28)
                Text("Tout l'historique, quelle que soit la période. Point gris : fiabilité faible.").font(.caption).foregroundStyle(Palette.encreDouce)
            }
        }
    }
}
