import Contenus
import Progression
import SwiftUI

/// Test de validation d'une leçon, puis révisions espacées : trois questions, un seul essai compte.
struct ValidationVue: View {
    let lecon: Lecon
    var revision = false
    var surFin: (() -> Void)?
    /// Affichée dans l'écran de la leçon, qui compte déjà le temps passé.
    var integree = false
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav
    @State private var questions: [Exercice] = []
    @State private var rang = 0
    @State private var justes = 0
    @State private var fini = false

    var body: some View {
        VStack(spacing: 0) {
            BarreProgression(valeur: questions.isEmpty ? 0 : fini ? 1 : Double(rang) / Double(questions.count)).padding(.horizontal, 16).padding(.vertical, 8)
            if fini { resultat }
            else if questions.indices.contains(rang) {
                ExerciceVue(exercice: questions[rang], numero: rang + 1, total: questions.count, test: revision ? String(localized: "Révision") : String(localized: "Test de validation")) { juste in
                    if juste { justes += 1 }
                    if rang + 1 < questions.count { rang += 1 } else { terminer() }
                }.id(rang)
            }
        }
        .fondIle().modifier(TempsSiSeule(actif: !integree))
        .navigationTitle(lecon.titre).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onAppear { if questions.isEmpty { preparer() } }
    }
    private func preparer() {
        questions = revision ? lecon.revision(tour: Magasin.commun.cartes["lecon-\(lecon.id)"]?.suivi.succes ?? 0) : lecon.validation
        rang = 0; justes = 0; fini = false
    }
    private func terminer() {
        Magasin.commun.valider(lecon: lecon.id, justes: justes, sur: questions.count)
        Retours.commun.jouer(reussi ? .victoire : .faux)
        Badges.verifier()
        fini = true
    }
    private var reussi: Bool { Double(justes) >= 0.6 * Double(questions.count) }

    private var resultat: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(reussi ? (revision ? "Toujours acquis" : "Leçon validée") : "Encore un effort").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre).accessibilityIdentifier("resultat-test")
                Text("Du premier coup : \(justes) sur \(questions.count).").foregroundStyle(Palette.encreDouce)
                if let c = Magasin.commun.cartes["lecon-\(lecon.id)"] {
                    Bulle(texte: reussi ? Text("Prochaine révision le \(c.date, format: .dateTime.day().month(.wide)).") : Text("La leçon reviendra très vite. Relis ce qui suit avant de recommencer."), ton: reussi ? .juste : .attention)
                }
                Carte {
                    TitreSection("À retenir")
                    ForEach(lecon.recapitulatif, id: \.self) { t in Label { Text(verbatim: t) } icon: { Image(systemName: "checkmark").foregroundStyle(Palette.fougere) } }
                }
                if let surFin { Button(revision ? "Continuer" : "Continuer la séance") { surFin() }.buttonStyle(.principal).accessibilityIdentifier("continuer") }
                else {
                    if reussi, let n = Parcours.prochaine, !revision { Button("Leçon suivante : \(n.titre)") { nav.apprendre = [.lecon(n.id)] }.buttonStyle(.principal) }
                    if !reussi { Button("Recommencer") { preparer() }.buttonStyle(.principal) }
                    Button("Retour au parcours") { fermer() }.buttonStyle(.secondaire).accessibilityIdentifier("retour-parcours")
                }
            }.padding(16)
        }
    }
}

private struct TempsSiSeule: ViewModifier {
    var actif: Bool
    func body(content: Content) -> some View { if actif { content.compterLeTemps() } else { content } }
}

/// Enchaîne les leçons validées dont la révision est due.
struct RevisionLeconsVue: View {
    @Environment(\.dismiss) private var fermer
    @State private var file: [Lecon]?
    @State private var faites = 0
    var body: some View {
        Group {
            if let l = file?.first { ValidationVue(lecon: l, revision: true, surFin: { faites += 1; file?.removeFirst() }).id(l.id) }
            else if file != nil {
                VStack(spacing: 16) {
                    ContentUnavailableView(faites > 0 ? "Révision terminée" : "Leçons à jour", systemImage: "checkmark.seal", description: faites > 0 ? Text("\(faites) leçons revues.") : Text("Aucune leçon à revoir pour l'instant."))
                    Button("Continuer") { fermer() }.buttonStyle(.principal).padding()
                }
            }
        }
        .fondIle().navigationBarTitleDisplayMode(.inline)
        .onAppear { if file == nil { file = Parcours.dues } }
    }
}
