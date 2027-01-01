import Charts
import Coach
import Contenus
import Progression
import SwiftUI

/// Niveau actuel et son évolution, sur la période choisie.
struct NiveauPeriode: View {
    var intervalle: ClosedRange<Date>
    private struct Point: Identifiable { var id: Date { jour }; var jour: Date; var valeur: Double }
    var body: some View {
        let d = Profil.commun.d
        let l = Dictionary(grouping: Magasin.commun.puzzles.filter { $0.classementApres != nil && intervalle.contains($0.date) }) { Calendar.current.startOfDay(for: $0.date) }
            .map { Point(jour: $0.key, valeur: $0.value.max { $0.date < $1.date }!.classementApres!) }.sorted { $0.jour < $1.jour }
        Carte {
            TitreSection("Niveau")
            HStack(alignment: .top) {
                nombre(d.jeu, "en parties"); nombre(d.puzzles, "en puzzles")
            }
            if l.count >= 2 {
                Chart(l) { LineMark(x: .value("Jour", $0.jour), y: .value("Niveau", $0.valeur)).foregroundStyle(Palette.lagon).lineStyle(.init(lineWidth: 2)) }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.twoDigits), collisionResolution: .greedy) } }
                    .chartYScale(domain: .automatic(includesZero: false)).frame(height: 130)
                    .accessibilityLabel("Évolution du niveau en puzzles")
                Text("Évolution du niveau en puzzles sur la période.").font(.caption).foregroundStyle(Palette.encreDouce)
            }
        }
    }
    private func nombre(_ g: Glicko2, _ t: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: "\(Int(g.classement.rounded()))").font(.title.bold().monospacedDigit()).fontDesign(.serif).foregroundStyle(Palette.lagon)
            Text(t).font(.subheadline).foregroundStyle(Palette.encreDouce)
            if g.estProvisoire { Text("encore provisoire").font(.caption).foregroundStyle(Palette.curcuma) }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

/// Exercices réussis au fil du temps, puis les derniers jours d'entraînement.
struct ActivitePeriode: View {
    var intervalle: ClosedRange<Date>
    private struct Lot: Identifiable { var id: Date { debut }; var debut: Date; var reussis: Int; var rates: Int; var total: Int { reussis + rates } }
    /// Par jour sur un mois, par semaine sur un trimestre, par mois au-delà.
    private func pas(_ l: [PuzzleFait]) -> Calendar.Component {
        let j = (l.last?.date ?? .now).timeIntervalSince(l.first?.date ?? .now) / 86400
        return j <= 31 ? .day : j <= 120 ? .weekOfYear : .month
    }
    var body: some View {
        let m = Magasin.commun, p = m.puzzles.filter { intervalle.contains($0.date) }, u = pas(p)
        let lots = Dictionary(grouping: p) { Calendar.current.dateInterval(of: u, for: $0.date)?.start ?? $0.date }
            .map { Lot(debut: $0.key, reussis: $0.value.count { $0.reussi }, rates: $0.value.count { !$0.reussi }) }.sorted { $0.debut < $1.debut }
        if !lots.isEmpty {
            let ok = p.count { $0.reussi }
            Carte {
                TitreSection("Exercices")
                Text("\(ok) réussis sur \(p.count), soit \(Int((100 * Double(ok) / Double(p.count)).rounded())) %.").font(.subheadline).foregroundStyle(Palette.encreDouce)
                Chart(lots) { l in
                    BarMark(x: .value("Date", l.debut, unit: u), y: .value("Puzzles", l.reussis)).foregroundStyle(Palette.fougere)
                    BarMark(x: .value("Date", l.debut, unit: u), y: .value("Puzzles", l.rates)).foregroundStyle(Palette.letchi.opacity(0.75))
                }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.twoDigits), collisionResolution: .greedy) } }
                .frame(height: 150).accessibilityLabel("Exercices réussis et manqués")
                HStack(spacing: 16) { legende("Réussis", Palette.fougere); legende("Manqués", Palette.letchi) }
                if p.count < 10 { Avertissement(texte: Text("Peu d'exercices : ces chiffres peuvent changer vite.")) }
            }
        }
        let jours = m.jours.values.filter { intervalle.contains($0.date) && $0.puzzles + $0.lecons + $0.parties > 0 }.sorted { $0.date > $1.date }
        if !jours.isEmpty {
            Carte {
                TitreSection("Historique des séances")
                ForEach(jours.prefix(10)) { j in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack { Text(j.date, format: .dateTime.weekday(.wide).day().month(.wide)).font(.subheadline.weight(.semibold)); Spacer(); if j.minutes >= 1 { Text(verbatim: StatistiquesVue.duree(j.minutes)).font(.subheadline.monospacedDigit()) } }
                        Text(verbatim: Self.detail(j)).font(.caption).foregroundStyle(Palette.encreDouce)
                    }.accessibilityElement(children: .combine)
                }
                if jours.count > 10 { Text("Les dix derniers jours actifs, sur \(jours.count).").font(.caption).foregroundStyle(Palette.encreDouce) }
            }
        }
    }
    private func legende(_ t: LocalizedStringKey, _ c: Color) -> some View { HStack(spacing: 6) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 12, height: 12); Text(t).font(.caption).foregroundStyle(Palette.encreDouce) } }
    static func detail(_ j: JourActif) -> String {
        var l: [String] = []
        if j.puzzles > 0 { l.append(String(localized: "\(j.puzzles) exercices")) }
        if j.lecons > 0 { l.append(String(localized: "\(j.lecons) leçons")) }
        if j.parties > 0 { l.append(String(localized: "\(j.parties) parties")) }
        return l.joined(separator: ", ")
    }
}
