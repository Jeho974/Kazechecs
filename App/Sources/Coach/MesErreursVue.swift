import Coach
import Progression
import ReglesEchecs
import SwiftUI

/// « Mes erreurs » : les positions tirées des parties du joueur, à rejouer et à revoir au bon moment.
struct MesErreursVue: View {
    @Environment(Navigateur.self) private var nav
    @State private var filtre = FiltreErreurs()
    var body: some View {
        let s = SuiviJoueur.commun, tout = s.mesErreurs
        let l = tout.filter { x in (filtre.exercice.map { x.faute.exercices.contains($0) } ?? true) && (filtre.faiblesse.map { f in x.faute.reconnues.contains { $0.faiblesse == f } } ?? true) }
        let dues = l.count { $0.carte.suivi.estDue() }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if tout.isEmpty {
                    if s.pret { ContentUnavailableView("Aucune erreur enregistrée", systemImage: "checkmark.seal", description: Text("Analyse une de tes parties : ses erreurs deviendront des exercices.")) }
                    else { ProgressView().frame(maxWidth: .infinity).padding(40) }
                } else {
                    Carte {
                        Text(dues == 0 ? "Rien à revoir aujourd'hui. Tu peux t'entraîner quand même." : "\(dues) positions à revoir maintenant.").font(.headline)
                        Button("Rejouer mes erreurs") { var f = filtre; f.dues = dues > 0; nav.puzzles.append(.erreurs(f)) }.buttonStyle(.principal).disabled(l.isEmpty).accessibilityIdentifier("rejouer-erreurs")
                        Text("Exercice").font(.caption.bold()).foregroundStyle(Palette.encreDouce)
                        Picker("Exercice", selection: $filtre.exercice) {
                            Text("Au choix de l'app").tag(ExerciceErreur?.none)
                            ForEach(ExerciceErreur.allCases) { e in Text(verbatim: "\(e.nom) (\(tout.count { $0.faute.exercices.contains(e) }))").tag(ExerciceErreur?.some(e)) }
                        }.pickerStyle(.menu).labelsHidden().accessibilityIdentifier("choix-exercice")
                        Text("Motif").font(.caption.bold()).foregroundStyle(Palette.encreDouce)
                        Picker("Motif", selection: $filtre.faiblesse) {
                            Text("Tous les motifs").tag(Faiblesse?.none)
                            ForEach(Faiblesse.allCases.filter { f in tout.contains { $0.faute.reconnues.contains { $0.faiblesse == f } } }) { Text(verbatim: $0.nom).tag(Faiblesse?.some($0)) }
                        }.pickerStyle(.menu).labelsHidden()
                    }
                    ForEach(l) { x in
                        Button { nav.puzzles.append(.erreurs(.init(une: x.faute.id))) } label: { LigneFaute(faute: x.faute, carte: x.carte) }.buttonStyle(.plain)
                            .contextMenu {
                                if x.faute.analyse != nil { Button("Voir la partie", systemImage: "chart.xyaxis.line") { nav.ouvrir(.bilan(x.faute.partie)) } }
                                Button("Ne plus réviser", systemImage: "trash", role: .destructive) { Magasin.commun.supprimer(x.carte) }
                            }
                    }
                    if l.isEmpty { Text("Aucune position ne correspond à ces choix.").foregroundStyle(Palette.encreDouce).frame(maxWidth: .infinity).padding() }
                }
            }.padding(16)
        }
        .fondIle().navigationTitle("Mes erreurs").navigationBarTitleDisplayMode(.inline)
        .task(id: s.signature) { await s.actualiser() }
    }
}

/// Enchaîne les positions choisies.
struct ErreursVue: View {
    var filtre: FiltreErreurs
    var objectif: Int?
    var surFin: ((Int, Int) -> Void)?
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav
    @State private var session: SessionErreurs?
    @State private var choix: ReponseCoach?

    var body: some View {
        Group { if let s = session { contenu(s) } else { Color.clear } }
            .fondIle().compterLeTemps().navigationTitle("Mes erreurs").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
            .task { if session == nil { let s = SessionErreurs(filtre, objectif: objectif); session = s; await s.demarrer() } }
            .onDisappear { session?.arreter() }
    }
    @ViewBuilder private func contenu(_ s: SessionErreurs) -> some View {
        switch s.etat {
        case .chargement: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .vide:
            VStack { ContentUnavailableView("Rien à rejouer", systemImage: "checkmark.seal", description: Text("Tes erreurs reviendront ici au bon moment.")); Button("Retour") { quitter(s) }.buttonStyle(.secondaire).padding() }
        case .termine:
            ScrollView { Carte {
                Text("Terminé").font(.title2.bold()).fontDesign(.serif)
                Text("\(s.reussis) réussis, \(s.rates) manqués.")
                Button("Continuer") { quitter(s) }.buttonStyle(.principal)
            }.padding(16) }
        default: exercice(s)
        }
    }
    private func exercice(_ s: SessionErreurs) -> some View {
        let a = s.faute?.analyse, montre = s.fini ? choix : nil
        return EcranEchiquier(espace: 10) {
            HStack {
                Image(systemName: s.camp == .blanc ? "circle" : "circle.fill").accessibilityHidden(true)
                Text(verbatim: s.exercice.nom).font(.headline).accessibilityIdentifier("exercice-erreur")
                Spacer()
                if let o = s.objectif { Pastille(texte: "\(s.total) sur \(o)") } else if s.restantes > 0 { Pastille(texte: "encore \(s.restantes)") }
            }.foregroundStyle(Palette.encre).padding(.horizontal, 12)
            Group {
                if let c = montre, let a { EchiquierVue(position: c.position(a), orientation: s.orientation, dernierCoup: c.vue == .apres ? a.coup : nil, fleches: c.flechesVue, marques: c.marques) }
                else { EchiquierVue(position: s.position, orientation: s.orientation, dernierCoup: s.dernier, fleches: s.fleche.map { [Fleche($0)] } ?? [], marques: marques(s), camps: s.camps, surCoup: { s.jouer($0) }) }
            }.cadreEchiquier()
            ScrollView { VStack(alignment: .leading, spacing: 12) { bas(s, a) }.padding(.horizontal, 12).padding(.bottom, 16) }.scrollBounceBehavior(.basedOnSize)
        }
    }
    private func marques(_ s: SessionErreurs) -> [Case: Marque] {
        var m: [Case: Marque] = [:]
        if let c = s.pieceIndice { m[c] = .attention }
        if let (c, x) = s.marque { m[c] = x }
        return m
    }
    @ViewBuilder private func bas(_ s: SessionErreurs, _ a: CoupAnalyse?) -> some View {
        if s.fini {
            Bulle(texte: Text(verbatim: s.message ?? ""), ton: s.etat == .reussi ? .juste : .attention)
            Button(s.restantes == 0 || s.objectif == s.total ? "Terminer" : "Suivant") { choix = nil; s.suivant() }.buttonStyle(.principal).accessibilityIdentifier("suivant")
            if let a, let f = s.faute {
                CoachVue(analyse: a, reconnues: f.reconnues, choix: $choix)
                if surFin == nil { Button("Voir la partie d'origine") { nav.ouvrir(.bilan(f.partie)) }.buttonStyle(.secondaire) }
            }
        } else {
            if s.etat == .verification { ProgressView("Stockfish vérifie…").frame(maxWidth: .infinity) }
            else if let m = s.message { Bulle(texte: Text(verbatim: m), ton: s.marque == nil ? .juste : .faux) }
            else { Bulle(texte: Text(verbatim: s.exercice.consigne)) }
            HStack {
                Button(s.pieceIndice == nil ? "Indice" : "Montrer le coup") { s.demanderIndice() }.buttonStyle(.secondaire)
                Button("Solution") { s.montrer() }.buttonStyle(.secondaire).accessibilityIdentifier("solution")
            }.disabled(s.etat == .verification)
        }
    }
    private func quitter(_ s: SessionErreurs) { if let surFin { surFin(s.reussis, s.rates) } else { fermer() } }
}
