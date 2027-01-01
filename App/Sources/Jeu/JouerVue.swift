import Moteurs
import Progression
import ReglesEchecs
import SwiftUI

/// Onglet « Jouer » : reprise, adversaires, Stockfish, deux joueurs, position.
struct JouerVue: View {
    @Environment(Navigateur.self) private var nav
    @Environment(\.dynamicTypeSize) private var tailleTexte
    @State private var sauvegardee: SessionPartie.Sauvegarde?
    @State private var remplacer: SessionPartie.Config?

    var body: some View {
        @Bindable var nav = nav
        NavigationStack(path: $nav.jouer) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let s = sauvegardee {
                        Carte {
                            TitreSection("Partie en cours")
                            HStack(spacing: 14) {
                                MiniEchiquier(position: s.partie.position, orientation: s.config.camp).frame(width: 96)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: SessionPartie.adversaire(s.config)?.nom ?? String(localized: "Deux joueurs")).font(.headline)
                                    Text("Coup \(s.partie.position.numeroCoup) · \(s.config.cadence?.texte ?? String(localized: "Sans limite"))").font(.subheadline).foregroundStyle(Palette.encreDouce)
                                }
                            }
                            Button("Reprendre la partie") { nav.jouer = [.reprise] }.buttonStyle(.principal)
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        TitreSection("Choisis ton adversaire")
                        Text("Leurs coups viennent de Maia-3, un réseau qui imite les joueurs humains de chaque niveau.").font(.subheadline).foregroundStyle(Palette.encreDouce)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: tailleTexte.isAccessibilitySize ? 300 : 160), spacing: 10)], spacing: 10) {
                            ForEach(Adversaire.tous) { a in
                                Button { nav.jouer.append(.config(a.id)) } label: { carteAdversaire(a) }.buttonStyle(.plain).accessibilityIdentifier("adversaire-\(a.id)")
                            }
                        }
                    }
                    Carte {
                        Button { nav.jouer.append(.config("stockfish")) } label: { LigneAcces(symbole: "cpu", titre: Text("Stockfish"), detail: Text("Dix niveaux, de 1320 à la force maximale")) }
                            .accessibilityIdentifier("jouer-stockfish")
                        Divider()
                        Button { nav.jouer.append(.config(nil)) } label: { LigneAcces(symbole: "person.2", titre: Text("Deux joueurs"), detail: Text("Sur cet iPhone, chacun son tour")) }
                            .accessibilityIdentifier("jouer-deux")
                        Divider()
                        Button { nav.jouer.append(.editeur) } label: { LigneAcces(symbole: "square.grid.3x3.square", titre: Text("Depuis une position"), detail: Text("Place les pièces ou colle une FEN")) }
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .fondIle()
            .navigationTitle("Jouer")
            .onAppear { sauvegardee = SessionPartie.sauvegardee() }
            .navigationDestination(for: RouteJeu.self) { r in
                switch r {
                case .config(let id): ConfigurationVue(adversaire: id, fen: nil) { lancer($0) }
                case .position(let fen): ConfigurationVue(adversaire: "stockfish", fen: fen) { lancer($0) }
                case .aveugle: ConfigurationVue(adversaire: "rose", fen: nil, aveugle: true) { lancer($0) }
                case .editeur: EditeurVue { nav.jouer.append(.position($0.fen)) }
                case .partie(let c, let id): HotePartie(config: c) { lancer($0) }.id(id)
                case .reprise: HotePartie(config: nil) { lancer($0) }
                }
            }
            .alert("Remplacer la partie en cours ?", isPresented: .init(get: { remplacer != nil }, set: { if !$0 { remplacer = nil } }), presenting: remplacer) { c in
                Button("Nouvelle partie", role: .destructive) { demarrer(c) }
                Button("Annuler", role: .cancel) {}
            } message: { _ in Text("La partie interrompue sera perdue.") }
        }
    }

    private func lancer(_ c: SessionPartie.Config) {
        if SessionPartie.sauvegardee() != nil { remplacer = c } else { demarrer(c) }
    }
    private func demarrer(_ c: SessionPartie.Config) {
        SessionPartie.effacerSauvegarde()
        nav.jouer = [.partie(c, UUID())]
    }
    private func carteAdversaire(_ a: Adversaire) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Portrait(symbole: a.symbole, niveau: a.niveau)
                Spacer()
                Text(verbatim: "\(a.niveau)").font(.subheadline.bold().monospacedDigit()).foregroundStyle(Palette.encreDouce)
            }
            Text(verbatim: a.nom).font(.headline).foregroundStyle(Palette.encre)
            Text(verbatim: a.accroche).font(.footnote).foregroundStyle(Palette.encreDouce).lineLimit(tailleTexte.isAccessibilitySize ? 6 : 2, reservesSpace: !tailleTexte.isAccessibilitySize).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.carte, in: .rect(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.trait) }
        .accessibilityElement(children: .combine)
    }
}

/// Réglages d'une nouvelle partie.
struct ConfigurationVue: View {
    /// Identifiant d'adversaire, « stockfish », ou `nil` pour deux joueurs.
    var adversaire: String?
    var fen: String?
    @State var aveugle = false
    var lancer: (SessionPartie.Config) -> Void

    @AppStorage("dernierNiveau") private var niveau = 2
    @AppStorage("derniereCadence") private var cadenceTexte = ""
    @AppStorage("dernierCoach") private var coach = true
    @AppStorage("retournement") private var retournement = false
    @State private var camp: Couleur?
    @State private var personnalisee = false
    @State private var minutes = 10
    @State private var increment = 5
    @State private var contreQui: String?

    private var cible: String? { fen == nil ? adversaire : contreQui }
    private var perso: Adversaire? { Adversaire.tous.first { $0.id == cible } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let fen, let p = try? Position(fen: fen) {
                    MiniEchiquier(position: p).frame(maxWidth: 220).frame(maxWidth: .infinity)
                    Carte {
                        Picker("Adversaire", selection: $contreQui) {
                            Text("Stockfish").tag(Optional("stockfish"))
                            ForEach(Adversaire.tous) { Text(verbatim: "\($0.nom) (\($0.niveau))").tag(Optional($0.id)) }
                            Text("Deux joueurs").tag(String?.none)
                        }
                    }
                }
                if let a = perso {
                    Carte {
                        HStack(spacing: 14) {
                            Portrait(symbole: a.symbole, niveau: a.niveau, taille: 64)
                            VStack(alignment: .leading) {
                                Text(verbatim: a.nom).font(.title2.bold()).fontDesign(.serif)
                                Text("Niveau \(a.niveau)").foregroundStyle(Palette.encreDouce)
                            }
                        }
                        Text(verbatim: a.description)
                    }
                }
                if cible == "stockfish" {
                    Carte {
                        TitreSection("Niveau")
                        let n = NiveauStockfish.tous[niveau - 1]
                        HStack {
                            Text(verbatim: "\(niveau)").font(.largeTitle.bold().monospacedDigit()).foregroundStyle(Palette.lagon)
                            Text(n.elo.map { "environ \($0)" } ?? "force maximale").foregroundStyle(Palette.encreDouce)
                        }
                        Slider(value: .init(get: { Double(niveau) }, set: { niveau = Int($0.rounded()) }), in: 1...10, step: 1) { Text("Niveau") }
                            .accessibilityValue(Text(verbatim: "\(niveau)"))
                    }
                }
                Carte {
                    TitreSection("Cadence")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        choix("Sans limite", !personnalisee && cadenceTexte.isEmpty) { personnalisee = false; cadenceTexte = "" }
                        ForEach(Cadence.proposees) { c in choix("\(c.texte)", !personnalisee && cadenceTexte == c.texte) { personnalisee = false; cadenceTexte = c.texte } }
                        choix("Autre", personnalisee) { personnalisee = true }
                    }
                    if personnalisee {
                        Stepper("\(minutes) minutes", value: $minutes, in: 1...180)
                        Stepper("Incrément : \(increment) s", value: $increment, in: 0...60)
                    }
                    if let c = cadence { Text("\(c.categorie.nom) : \(c.secondes / 60) min par joueur, plus \(c.increment) s par coup.").font(.footnote).foregroundStyle(Palette.encreDouce) }
                }
                if cible != nil {
                    Carte {
                        TitreSection("Tes pièces")
                        HStack(spacing: 8) {
                            choix("Blancs", camp == .blanc) { camp = .blanc }
                            choix("Hasard", camp == nil) { camp = nil }
                            choix("Noirs", camp == .noir) { camp = .noir }
                        }
                    }
                    Carte {
                        Toggle(isOn: $aveugle) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("À l'aveugle").font(.headline)
                                Text("Les pièces sont masquées : suis la partie de tête.").font(.footnote).foregroundStyle(Palette.encreDouce)
                            }
                        }
                        Divider()
                        Toggle(isOn: $coach) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Avec coach").font(.headline)
                                Text(coach ? "Indices, alerte avant une gaffe et reprise de coup. La pendule attend pendant ses calculs." : "Aucune aide, comme en compétition.")
                                    .font(.footnote).foregroundStyle(Palette.encreDouce)
                            }
                        }.accessibilityIdentifier("coach")
                    }
                } else {
                    Carte { Toggle("Retourner l'échiquier à chaque coup", isOn: $retournement) }
                }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: nature.compte ? "chart.line.uptrend.xyaxis" : "info.circle").foregroundStyle(Palette.lagon).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: nature.nom).font(.headline).foregroundStyle(Palette.encre)
                        Text(verbatim: nature.explication).font(.footnote).foregroundStyle(Palette.encreDouce)
                    }
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("nature")
            }
            .padding(16)
        }
        // Toujours visible, même sur un petit iPhone ou avec un très grand texte.
        .safeAreaInset(edge: .bottom) {
            Button("Commencer") {
                lancer(.init(adversaire: cible, niveauStockfish: cible == "stockfish" ? niveau : nil, camp: cible == nil ? .blanc : camp ?? Couleur.allCases.randomElement()!,
                             cadence: cadence, coach: cible != nil && coach, fen: fen, retournement: retournement, aveugle: cible != nil && aveugle))
            }
            .buttonStyle(.principal).accessibilityIdentifier("commencer")
            .padding(.horizontal, 16).padding(.vertical, 8).background(Palette.fond)
        }
        .fondIle()
        .navigationTitle("Nouvelle partie").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { if fen != nil, contreQui == nil { contreQui = "stockfish" } }
    }
    private var nature: NaturePartie { .init(aDeux: cible == nil, coach: cible != nil && coach, positionChoisie: fen != nil) }
    private var cadence: Cadence? { personnalisee ? Cadence(minutes: minutes, increment: increment) : Cadence.proposees.first { $0.texte == cadenceTexte } }
    private func choix(_ t: LocalizedStringKey, _ actif: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(actif ? Palette.surLagon : Palette.encre)
                .background(actif ? Palette.lagon : Palette.fond, in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.trait) }
        }
        .buttonStyle(.plain).accessibilityAddTraits(actif ? .isSelected : [])
    }
}

/// Garde la session en vie tant que l'écran est affiché.
private struct HotePartie: View {
    /// `nil` : reprise de la partie sauvegardée.
    var config: SessionPartie.Config?
    var rejouer: (SessionPartie.Config) -> Void
    @State private var session: SessionPartie?
    @State private var cherchee = false
    var body: some View {
        Group {
            if let session { PartieVue(session: session, rejouer: rejouer) }
            else if cherchee { ContentUnavailableView("Aucune partie à reprendre", systemImage: "checkerboard.rectangle") }
            else { Color.clear }
        }
        .fondIle()
        .onAppear {
            guard session == nil else { return }
            session = config.map(SessionPartie.init) ?? SessionPartie.sauvegardee().map(SessionPartie.init)
            cherchee = true
        }
    }
}
