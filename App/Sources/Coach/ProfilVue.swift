import Coach
import Contenus
import Progression
import ReglesEchecs
import SwiftUI

extension ScoreCompetence {
    enum Urgence { case haute, moyenne, basse
        var nom: LocalizedStringKey { switch self { case .haute: "Priorité haute"; case .moyenne: "Priorité moyenne"; case .basse: "Priorité basse" } }
        var couleur: Color { switch self { case .haute: Palette.letchi; case .moyenne: Palette.curcuma; case .basse: Palette.fougere } }
    }
    var urgence: Urgence? { score == nil ? nil : priorite >= 30 ? .haute : priorite >= 15 ? .moyenne : .basse }
}

/// Profil de compétences : dix-sept scores, tous tirés des parties et des puzzles du joueur.
struct ProfilVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let s = SuiviJoueur.commun, connus = s.competences.filter { $0.score != nil }.sorted { $0.priorite > $1.priorite }, inconnus = s.competences.filter { $0.score == nil }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Carte {
                    Text("Calculé à partir de \(s.partiesAnalysees) parties analysées et de tes derniers puzzles.")
                    if let p = Profil.commun.d.placement { Text("Test de placement du \(p.date.formatted(date: .abbreviated, time: .omitted)) : environ \(Int(p.niveau.rounded())).").font(.subheadline).foregroundStyle(Palette.encreDouce) }
                    if s.partiesAnalysees < 3 { Bulle(texte: Text("Analyse au moins trois de tes parties : la plupart des compétences viennent de là."), ton: .attention) }
                    if !s.habitudes.isEmpty {
                        Divider()
                        Button { nav.apprendre.append(.habitudes) } label: { LigneAcces(symbole: "repeat", titre: Text("Tes erreurs récurrentes"), detail: Text("\(s.habitudes.count(where: \.estRecurrente)) habitudes repérées"), couleur: Palette.letchi) }.buttonStyle(.plain).accessibilityIdentifier("habitudes")
                    }
                }
                if !connus.isEmpty {
                    TitreSection("Par priorité de travail")
                    ForEach(connus) { ligne($0) }
                }
                if !inconnus.isEmpty {
                    TitreSection("Pas encore assez de données")
                    Carte {
                        ForEach(inconnus) { c in
                            Button { nav.apprendre.append(.competence(c.competence)) } label: {
                                HStack { Text(verbatim: c.competence.nom).foregroundStyle(Palette.encre); Spacer(); Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Palette.encreDouce).accessibilityHidden(true) }.frame(minHeight: 36).contentShape(.rect)
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Text("Scores de 0 à 100, propres à l'app. Ils montrent tes progrès et ne sont pas un classement officiel.").font(.footnote).foregroundStyle(Palette.encreDouce)
            }.padding(16)
        }
        .overlay { if !s.pret { ProgressView() } }
        .fondIle().navigationTitle("Mon profil").navigationBarTitleDisplayMode(.inline)
        .task(id: s.signature) { await s.actualiser() }
    }
    private func ligne(_ c: ScoreCompetence) -> some View {
        Button { nav.apprendre.append(.competence(c.competence)) } label: {
            Carte(espacement: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: c.competence.nom).font(.headline).foregroundStyle(Palette.encre)
                    Spacer()
                    Text(verbatim: "\(Int((c.score ?? 0).rounded()))").font(.title2.bold().monospacedDigit()).foregroundStyle(Palette.encre)
                }
                BarreProgression(valeur: (c.score ?? 0) / 100)
                Enroulement {
                    if let u = c.urgence { Pastille(texte: u.nom, couleur: u.couleur) }
                    Pastille(texte: "\(c.fiabilite.nom)", couleur: Palette.encreDouce)
                    if let e = c.evolution { EvolutionVue(ecart: e) }
                }
            }.contentShape(.rect)
        }.buttonStyle(.plain).accessibilityIdentifier("competence-\(c.competence.rawValue)")
    }
}

struct EvolutionVue: View {
    var ecart: Double
    var body: some View {
        let n = Int(ecart.rounded())
        Pastille(texte: abs(n) < 3 ? "Stable" : n > 0 ? "En progrès : +\(n)" : "En baisse : −\(-n)", symbole: abs(n) < 3 ? "arrow.right" : n > 0 ? "arrow.up.right" : "arrow.down.right", couleur: abs(n) < 3 ? Palette.encreDouce : n > 0 ? Palette.fougere : Palette.letchi)
    }
}

struct CompetenceVue: View {
    var competence: Competence
    var body: some View {
        let c = SuiviJoueur.commun.competences.first { $0.competence == competence }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Carte {
                    if let c, let s = c.score {
                        HStack(alignment: .firstTextBaseline) { Text(verbatim: "\(Int(s.rounded()))").font(.system(.largeTitle, design: .serif).bold()).foregroundStyle(Palette.lagon); Text("sur 100").foregroundStyle(Palette.encreDouce) }
                        BarreProgression(valeur: s / 100)
                        Enroulement { if let u = c.urgence { Pastille(texte: u.nom, couleur: u.couleur) }; if let e = c.evolution { EvolutionVue(ecart: e) } }
                    } else { Text("Pas encore assez de données pour un score honnête.").font(.headline) }
                    Text(verbatim: competence.mesure).foregroundStyle(Palette.encreDouce)
                }
                if let c {
                    Carte {
                        TitreSection("Sur quoi il repose")
                        fait("Fiabilité", c.score == nil ? Text("–") : Text(verbatim: "\(c.fiabilite.nom) (\(Int((c.confiance * 100).rounded())) %)"))
                        fait("Exercices", Text(c.exercices, format: .number))
                        fait("Positions analysées", Text(c.positions, format: .number))
                        fait("Parties", Text(c.parties, format: .number))
                        fait("Dernière donnée", c.derniere.map { Text($0, format: .dateTime.day().month().year()) } ?? Text("–"))
                    }
                }
                ConseilsVue(conseil: .pour(competence))
            }.padding(16)
        }
        .fondIle().navigationTitle(competence.nom).navigationBarTitleDisplayMode(.inline)
        .task(id: SuiviJoueur.commun.signature) { await SuiviJoueur.commun.actualiser() }
    }
    private func fait(_ t: LocalizedStringKey, _ v: Text) -> some View {
        HStack { Text(t); Spacer(); v.monospacedDigit().foregroundStyle(Palette.encreDouce).multilineTextAlignment(.trailing) }.font(.subheadline).accessibilityElement(children: .combine)
    }
}

/// Leçon et puzzles conseillés pour un point à travailler.
struct ConseilsVue: View {
    var conseil: Conseil
    @Environment(Navigateur.self) private var nav
    var body: some View {
        Carte {
            TitreSection("Pour progresser")
            if let l = conseil.lecon { Button { nav.apprendre.append(.lecon(l.id)) } label: { LigneAcces(symbole: "graduationcap", titre: Text(verbatim: l.titre), detail: Text(Magasin.commun.lecons[l.id] == nil ? "Leçon conseillée" : "Leçon à revoir")) } }
            if let t = conseil.theme, let n = ThemesPuzzles.noms[t] {
                Divider()
                Button { nav.ouvrir(.session(.theme(t))) } label: { LigneAcces(symbole: "puzzlepiece", titre: Text(verbatim: n), detail: Text("Puzzles sur ce thème, à ton niveau"), couleur: Palette.curcuma) }.accessibilityIdentifier("conseil-puzzles")
            }
        }.buttonStyle(.plain)
    }
}

// MARK: Erreurs récurrentes

struct HabitudesVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let h = SuiviJoueur.commun.habitudes, r = h.filter(\.estRecurrente), i = h.filter { !$0.estRecurrente }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let n = h.first?.surParties { Text("Sur tes \(n) dernières parties analysées.").foregroundStyle(Palette.encreDouce) }
                if h.isEmpty { ContentUnavailableView("Rien à signaler", systemImage: "checkmark.seal", description: Text("Analyse tes parties : les erreurs qui reviennent apparaîtront ici.")) }
                if !r.isEmpty { TitreSection("Ce qui revient"); ForEach(r) { ligne($0) } }
                if !i.isEmpty {
                    TitreSection("Erreurs isolées")
                    Text("Vues une ou deux fois : sans doute des accidents.").font(.subheadline).foregroundStyle(Palette.encreDouce)
                    ForEach(i) { ligne($0) }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }
        .fondIle().navigationTitle("Erreurs récurrentes").navigationBarTitleDisplayMode(.inline)
        .task(id: SuiviJoueur.commun.signature) { await SuiviJoueur.commun.actualiser() }
    }
    private func ligne(_ h: Habitude) -> some View {
        Button { nav.apprendre.append(.faiblesse(h.faiblesse)) } label: {
            Carte { LigneAcces(symbole: h.estRecurrente ? "repeat" : "1.circle", titre: Text(verbatim: h.faiblesse.nom), detail: Text("\(h.fois) fois, dans \(h.parties) parties sur \(h.surParties)"), couleur: h.estRecurrente ? Palette.letchi : Palette.encreDouce) }
        }.buttonStyle(.plain).accessibilityIdentifier("habitude-\(h.faiblesse.rawValue)")
    }
}

struct FaiblesseVue: View {
    var faiblesse: Faiblesse
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let s = SuiviJoueur.commun, h = s.habitudes.first { $0.faiblesse == faiblesse }
        let e = s.fautes.values.filter { f in f.reconnues.contains { $0.faiblesse == faiblesse } }.sorted { ($0.date, $0.id) > ($1.date, $1.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Carte {
                    if let h {
                        Pastille(texte: h.estRecurrente ? "Erreur récurrente" : "Erreur isolée", couleur: h.estRecurrente ? Palette.letchi : Palette.encreDouce)
                        Text("\(h.fois) fois, dans \(h.parties) parties sur \(h.surParties)").font(.headline)
                    }
                    Bulle(texte: Text(verbatim: faiblesse.repere))
                    if !e.isEmpty { Button("Rejouer ces positions") { nav.ouvrir(.erreurs(.init(faiblesse: faiblesse))) }.buttonStyle(.principal).accessibilityIdentifier("rejouer-faiblesse") }
                }
                ConseilsVue(conseil: .pour(faiblesse))
                if !e.isEmpty {
                    TitreSection("Dans tes parties")
                    ForEach(e.prefix(10)) { f in Button { nav.ouvrir(.erreurs(.init(une: f.id))) } label: { LigneFaute(faute: f) }.buttonStyle(.plain) }
                }
            }.padding(16)
        }
        .fondIle().navigationTitle(faiblesse.nom).navigationBarTitleDisplayMode(.inline)
        .task(id: s.signature) { await s.actualiser() }
    }
}

struct LigneFaute: View {
    var faute: FauteJoueur
    var carte: Revision?
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            MiniEchiquier(position: faute.position, orientation: faute.position.trait).frame(width: 78)
            VStack(alignment: .leading, spacing: 4) {
                (faute.joue.map { Text("Tu as joué \(noter($0, dans: faute.position))") } ?? Text("Position à retrouver")).font(.headline).foregroundStyle(Palette.encre)
                if !faute.titre.isEmpty { Text(verbatim: "\(faute.titre) · \(faute.date.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(Palette.encreDouce) }
                Text(verbatim: details).font(.caption).foregroundStyle(Palette.encreDouce)
                if let c = carte { Text(c.suivi.estDue() ? "À revoir maintenant" : "Prochaine révision : \(c.suivi.echeance.formatted(date: .abbreviated, time: .omitted))").font(.caption.bold()).foregroundStyle(c.suivi.estDue() ? Palette.letchi : Palette.fougere) }
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .padding(10).background(Palette.carte, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.trait) }
        .contentShape(.rect).accessibilityElement(children: .combine)
    }
    private var details: String {
        [faute.reconnues.first?.faiblesse.nom, faute.analyse.map { "−\(Int($0.perte.rounded())) %" }, faute.difficulte.map { String(localized: "difficulté \($0 / 50 * 50)") }].compactMap(\.self).joined(separator: " · ")
    }
}
