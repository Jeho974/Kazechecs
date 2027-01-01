import Contenus
import Progression
import ReglesEchecs
import SwiftUI

/// Onglet « Puzzles ».
struct PuzzlesVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        @Bindable var nav = nav
        NavigationStack(path: $nav.puzzles) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    let d = Profil.commun.d, cartes = Magasin.commun.cartesDues()
                    let dues = cartes.count { if case .puzzle = $0.sujet { true } else { false } }, erreurs = cartes.count { if case .erreur = $0.sujet { true } else { false } }
                    Carte {
                        Text("Ton niveau en puzzles").font(.subheadline).foregroundStyle(Palette.encreDouce)
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: "\(Int(d.puzzles.classement.rounded()))").font(.system(.largeTitle, design: .serif).bold()).foregroundStyle(Palette.lagon)
                            if d.puzzles.estProvisoire { Pastille(texte: "Provisoire", couleur: Palette.curcuma) }
                        }
                        Button("Commencer") { nav.puzzles.append(.session(.adaptatif)) }.buttonStyle(.principal).accessibilityIdentifier("puzzles-adaptatif")
                        Text("La difficulté s'adapte à tes résultats.").font(.footnote).foregroundStyle(Palette.encreDouce)
                    }
                    Carte {
                        acces("calendar", "Puzzle du jour", d.dernierPuzzleDuJour == Date.now.numeroDeJour ? "Fait aujourd'hui" : "Le même toute la journée", .session(.jour))
                        Divider()
                        acces("figure.walk.motion", "Mes erreurs", erreurs == 0 ? "Les positions de tes parties, à rejouer" : "\(erreurs) positions à revoir", .mesErreurs).accessibilityIdentifier("mes-erreurs")
                        Divider()
                        acces("arrow.counterclockwise", "Revoir mes puzzles", dues == 0 ? "Rien à revoir pour l'instant" : "\(dues) puzzles à revoir", .session(.revision))
                        Divider()
                        acces("tag", "Par thème", "Fourchettes, clouages, mats, finales…", .themes)
                    }
                    Carte {
                        TitreSection("Contre la montre")
                        acces("timer", "Course de 3 minutes", "Record : \(d.recordCourse)", .session(.course(3)))
                        Divider()
                        acces("timer", "Course de 5 minutes", "Le même record, plus de temps", .session(.course(5)))
                        Divider()
                        acces("heart", "Survie", "Une erreur et c'est fini · record : \(d.recordSurvie)", .session(.survie))
                    }
                    Text("100 000 puzzles issus de parties réelles, publiés par Lichess dans le domaine public.").font(.footnote).foregroundStyle(Palette.encreDouce)
                }
                .padding(16)
            }
            .fondIle()
            .navigationTitle("Puzzles")
            .navigationDestination(for: RoutePuzzles.self) { r in
                switch r {
                case .session(let m): HotePuzzles(mode: m)
                case .themes: ThemesVue()
                case .mesErreurs: MesErreursVue()
                case .erreurs(let f): ErreursVue(filtre: f)
                }
            }
        }
    }
    private func acces(_ s: String, _ t: LocalizedStringKey, _ d: LocalizedStringKey, _ r: RoutePuzzles) -> some View {
        Button { nav.puzzles.append(r) } label: { LigneAcces(symbole: s, titre: Text(t), detail: Text(d)) }.buttonStyle(.plain)
    }
}

struct ThemesVue: View {
    @Environment(Navigateur.self) private var nav
    @State private var nombres: [String: Int] = [:]
    var body: some View {
        let bilans = Dictionary(Magasin.commun.bilansThemes.map { ($0.theme, $0) }) { a, _ in a }
        List {
            ForEach(ThemesPuzzles.groupes) { g in
                Section(g.nom) {
                    ForEach(g.themes, id: \.self) { t in
                        Button { nav.puzzles.append(.session(.theme(t))) } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(verbatim: ThemesPuzzles.noms[t] ?? t).foregroundStyle(Palette.encre)
                                    if let b = bilans[t] { Text("\(Int(Double(b.reussis) / Double(max(1, b.total)) * 100)) % de réussite sur \(b.total)").font(.caption).foregroundStyle(Palette.encreDouce) }
                                }
                                Spacer()
                                if let n = nombres[t] { Text(n, format: .number).font(.footnote.monospacedDigit()).foregroundStyle(Palette.encreDouce) }
                            }
                        }
                    }
                }
                .listRowBackground(Palette.carte)
            }
        }
        .scrollContentBackground(.hidden).fondIle()
        .navigationTitle("Thèmes").navigationBarTitleDisplayMode(.inline)
        .task { nombres = Dictionary(uniqueKeysWithValues: ((try? await Bases.puzzles?.themes()) ?? []).map { ($0.id, $0.nombre) }) }
    }
}

/// Garde la session en vie pendant l'affichage.
struct HotePuzzles: View {
    var mode: ModePuzzles
    var objectif: Int?
    /// Puzzles réussis et manqués, pour la séance.
    var surFin: ((Int, Int) -> Void)?
    @State private var session: SessionPuzzles?
    var body: some View {
        Group { if let session { PuzzleVue(s: session, recommencer: { self.session = SessionPuzzles(mode, objectif: objectif) }, surFin: surFin).id(ObjectIdentifier(session)) } else { Color.clear } }
            .fondIle().compterLeTemps()
            .toolbar(.hidden, for: .tabBar)
            .onAppear { if session == nil { session = SessionPuzzles(mode, objectif: objectif) } }
            .onDisappear { session?.arreter() }
    }
}

struct PuzzleVue: View {
    @State var s: SessionPuzzles
    var recommencer: () -> Void
    var surFin: ((Int, Int) -> Void)?
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav

    var body: some View {
        EcranEchiquier(espace: 10) {
            entete
            EchiquierVue(position: s.position, orientation: s.camp, dernierCoup: s.dernier, fleches: s.fleche.map { [Fleche($0)] } ?? [],
                         marques: marques, camps: s.camps, surCoup: { s.jouer($0) }).cadreEchiquier()
            ScrollView { bas.padding(.horizontal, 12) }.scrollBounceBehavior(.basedOnSize)
        }
        .navigationTitle(titre).navigationBarTitleDisplayMode(.inline)
        .onAppear { s.demarrer() }
    }
    private var marques: [Case: Marque] {
        var m: [Case: Marque] = [:]
        if let c = s.pieceIndice { m[c] = .attention }
        if let (c, x) = s.marque { m[c] = x }
        return m
    }
    private var titre: LocalizedStringKey {
        switch s.mode {
        case .adaptatif: "Puzzles"
        case .theme(let t): "\(ThemesPuzzles.noms[t] ?? "")"
        case .course: "Course"
        case .survie: "Survie"
        case .jour: "Puzzle du jour"
        case .revision: "Révision"
        }
    }
    private var entete: some View {
        HStack {
            Image(systemName: s.camp == .blanc ? "circle" : "circle.fill").accessibilityHidden(true)
            Text(s.camp == .blanc ? "Aux Blancs de jouer" : "Aux Noirs de jouer").font(.headline).accessibilityIdentifier("trait")
            Spacer()
            if let e = s.echeance, s.etat != .termine { Text(timerInterval: Date.now...max(.now, e), countsDown: true).font(.title3.bold().monospacedDigit()).foregroundStyle(Palette.letchi) }
            if s.enchaine || s.objectif != nil { Pastille(texte: s.objectif.map { "\(s.total) sur \($0)" } ?? "\(s.reussis) réussis", symbole: "checkmark", couleur: Palette.fougere) }
        }
        .foregroundStyle(Palette.encre).padding(.horizontal, 12)
    }

    @ViewBuilder private var bas: some View {
        VStack(spacing: 12) {
            switch s.etat {
            case .chargement: ProgressView().padding()
            case .vide:
                ContentUnavailableView(s.mode == .revision ? "Rien à revoir" : "Aucun puzzle", systemImage: "checkmark.seal", description: Text(s.mode == .revision ? "Tes puzzles manqués reviendront ici au bon moment." : "Essaie un autre thème."))
                Button("Retour") { quitter() }.buttonStyle(.secondaire)
            case .resolution:
                if let e = s.explication { Bulle(texte: Text(verbatim: e), ton: .faux) }
                if s.peutMontrer {
                    HStack {
                        Button(s.pieceIndice == nil ? "Indice" : "Montrer le coup") { s.demanderIndice() }.buttonStyle(.secondaire)
                        Button("Solution") { s.montrer() }.buttonStyle(.secondaire).accessibilityIdentifier("solution")
                    }
                }
            case .reussi, .rate:
                if !s.enchaine { resultat }
            case .termine: fin
            }
        }
    }
    @ViewBuilder private var resultat: some View {
        Bulle(texte: s.etat == .reussi ? Text("Bien joué !") : Text("Tu le reverras bientôt, au bon moment."), ton: s.etat == .reussi ? .juste : .attention)
        HStack(spacing: 8) {
            if let p = s.puzzle { Pastille(texte: "Difficulté \(p.classement)") }
            if let v = s.variation { Pastille(texte: "\(v >= 0 ? "+" : "−")\(abs(v))", symbole: v >= 0 ? "arrow.up" : "arrow.down", couleur: v >= 0 ? Palette.fougere : Palette.letchi) }
            Spacer()
        }
        if !s.themes.isEmpty { Enroulement { ForEach(s.themes, id: \.self) { Pastille(texte: "\(ThemesPuzzles.noms[$0] ?? "")", couleur: Palette.encreDouce) } } }
        if s.etat == .rate, let l = s.themes.compactMap({ ThemesPuzzles.lecons[$0] }).first, let c = Contenus.lecon(l), surFin == nil {
            Button("Revoir la leçon « \(c.titre) »") { nav.ouvrir(.lecon(l)) }.font(.subheadline)
        }
        if s.mode == .jour { Button("Terminé") { quitter() }.buttonStyle(.principal) }
        else { Button(s.objectif == s.total ? "Terminer" : "Suivant") { s.suivant() }.buttonStyle(.principal).accessibilityIdentifier("suivant") }
        if let p = s.puzzle, surFin == nil { Button("Analyser la position") { nav.ouvrir(.libre(p.depart.fen)) }.font(.subheadline) }
    }
    private var fin: some View {
        Carte {
            Text(s.record ? "Nouveau record !" : "Terminé").font(.title2.bold()).fontDesign(.serif)
            Text("\(s.reussis) réussis, \(s.rates) manqués.")
            Button("Continuer") { quitter() }.buttonStyle(.principal)
            if surFin == nil, s.mode != .revision { Button("Recommencer") { recommencer() }.buttonStyle(.secondaire) }
        }
    }
    private func quitter() { if let surFin { surFin(s.reussis, s.rates) } else { fermer() } }
}
