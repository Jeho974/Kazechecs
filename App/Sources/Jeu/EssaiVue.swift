import Moteurs
import ReglesEchecs
import SwiftUI

/// Écran de la version 0.1.0 : une partie simple contre Stockfish, pour valider la chaîne d'installation.
struct EssaiVue: View {
    @State private var partie = Partie()
    @State private var orientation = Couleur.blanc
    @State private var camp = Couleur.blanc
    @State private var ligne: LigneAnalyse?
    @State private var reflechit = false
    @State private var erreur: String?
    @State private var tache: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    Text("KazÉchecs").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                    Frise()
                }
                EchiquierVue(position: partie.position, orientation: orientation, dernierCoup: partie.coups.last,
                             camps: partie.finAutomatique == nil ? [camp] : []) { jouer($0) }
                Carte {
                    Text(statut).font(.headline).accessibilityIdentifier("statut")
                    if let ligne {
                        let e = ligne.evaluation.pourBlancs(trait: camp.adverse)
                        Text("Évaluation \(e.texte), profondeur \(ligne.profondeur), \(ligne.noeudsParSeconde / 1000) k nœuds/s")
                            .font(.subheadline.monospacedDigit()).foregroundStyle(Palette.encreDouce)
                    }
                    if let erreur { Text(erreur).foregroundStyle(Palette.letchi) }
                    if !partie.coups.isEmpty {
                        Text(verbatim: Notation.suite(partie.coups, depuis: partie.depart)).font(.callout)
                            .accessibilityIdentifier("coups")
                    }
                }
                HStack {
                    Button("Nouvelle partie") { recommencer(camp) }.buttonStyle(.principal)
                    Button("Changer de camp") { recommencer(camp.adverse) }.buttonStyle(.secondaire)
                }
                Text("Version d'essai \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") avec Stockfish 19 embarqué.")
                    .font(.footnote).foregroundStyle(Palette.encreDouce)
            }
            .padding(12)
        }
        .fondIle()
    }

    private var statut: LocalizedStringKey {
        if let f = partie.finAutomatique { return "Partie terminée : \(f.raison.texte)." }
        if reflechit { return "Stockfish réfléchit…" }
        return partie.position.trait == camp ? "À toi de jouer." : "Au tour de Stockfish."
    }
    private func jouer(_ c: Coup) {
        guard partie.jouer(c) else { return }
        repondre()
    }
    private func recommencer(_ c: Couleur) {
        tache?.cancel()
        camp = c; orientation = c; partie = Partie(); ligne = nil; erreur = nil
        if c == .noir { repondre() }
    }
    private func repondre() {
        guard partie.finAutomatique == nil else { return }
        reflechit = true
        tache?.cancel()
        tache = Task {
            do {
                let r = try await Regie.commune.stockfish.resultat(partie, limite: .duree(.milliseconds(600)))
                ligne = r.premiere
                if let c = r.meilleur { partie.jouer(c) }
            } catch is CancellationError { return } catch { erreur = error.localizedDescription }
            reflechit = false
        }
    }
}
