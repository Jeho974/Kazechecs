import SwiftUI

struct RacineVue: View {
    @State private var nav = Navigateur.commun
    @Environment(\.scenePhase) private var phase
    @State private var bienvenue = !Profil.commun.d.accueilFait && !Essais.actifs
    @Environment(\.accessibilityReduceMotion) private var animationsReduites
    var body: some View {
        @Bindable var badges = Badges.commun
        TabView(selection: $nav.onglet) {
            Tab("Accueil", systemImage: "house", value: Onglet.accueil) { AccueilVue() }
            Tab("Jouer", systemImage: "checkerboard.rectangle", value: Onglet.jouer) { JouerVue() }
            Tab("Apprendre", systemImage: "graduationcap", value: Onglet.apprendre) { ApprendreVue() }
            Tab("Puzzles", systemImage: "puzzlepiece", value: Onglet.puzzles) { PuzzlesVue() }
            Tab("Analyse", systemImage: "chart.xyaxis.line", value: Onglet.analyse) { AnalyseVue() }
        }
        .tabViewStyle(.sidebarAdaptable)
        .environment(nav)
        .task { Lancement.afficher() }
        .tint(Palette.lagon)
        .preferredColorScheme(Reglages.commun.apparence.schema)
        .overlay(alignment: .top) {
            if let b = badges.nouveau {
                HStack(spacing: 12) {
                    Image(systemName: b.symbole).font(.title2).foregroundStyle(Palette.curcuma)
                    VStack(alignment: .leading) { Text("Badge obtenu").font(.caption).foregroundStyle(Palette.encreDouce); Text(b.nom).font(.headline).foregroundStyle(Palette.encre) }
                }
                .padding(.horizontal, 18).padding(.vertical, 10).background(Palette.carte, in: .capsule).overlay { Capsule().strokeBorder(Palette.curcuma.opacity(0.6)) }
                .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                .transition(animationsReduites ? .opacity : .move(edge: .top).combined(with: .opacity)).accessibilityElement(children: .combine)
                .onTapGesture { badges.nouveau = nil }
                .task(id: b.id) { try? await Task.sleep(for: .seconds(3)); badges.nouveau = nil }
            }
        }
        .animation(.snappy, value: badges.nouveau?.id)
        .fullScreenCover(isPresented: $bienvenue) { BienvenueVue { bienvenue = false; Profil.commun.d.accueilFait = true } }
        .onChange(of: phase) { _, p in
            if p != .inactive { Task { await Rappels.actualiser() } }
            if p == .active { Chronometre.commun.reprendre(); Task { await Regie.commune.reveiller() } } else if p == .background { Chronometre.commun.suspendre(); Task { await Regie.commune.suspendre() } }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in Task { await Regie.commune.liberer() } }
    }
}

/// Premier lancement : niveau de départ.
struct BienvenueVue: View {
    var finir: () -> Void
    @State private var test = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Bienvenue dans KazÉchecs").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                    Frise()
                    Text("Jouer, apprendre, résoudre, analyser : tout fonctionne sans Internet et sans compte.")
                    TitreSection("Par où commencer ?")
                    choix("Je découvre les échecs", "Les règles, pas à pas", "sun.max") { partir(1, 700) }
                    choix("Je connais les règles", "Ne plus perdre de pièces, mater, débuter", "leaf") { partir(2, 1000) }
                    choix("Je veux passer le test", "De 10 à 25 exercices, adaptés à tes réponses", "checklist") { test = true }
                    Text("Tu pourras repasser le test à tout moment depuis les réglages.").font(.footnote).foregroundStyle(Palette.encreDouce)
                }.padding(20)
            }
            .fondIle()
            .navigationDestination(isPresented: $test) {
                PlacementVue(surFin: finir)
            }
        }
        .interactiveDismissDisabled()
    }
    private func partir(_ n: Int, _ classement: Double) {
        Profil.commun.d.niveauOuvert = n
        Profil.commun.d.puzzles.classement = classement; Profil.commun.d.jeu.classement = classement
        finir()
    }
    private func choix(_ t: LocalizedStringKey, _ d: LocalizedStringKey, _ s: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Carte { LigneAcces(symbole: s, titre: Text(t), detail: Text(d)) } }.buttonStyle(.plain)
    }
}
