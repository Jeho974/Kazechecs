import Coach
import Contenus
import Moteurs
import Progression
import ReglesEchecs
import SwiftUI

/// Accueil : séance du jour, reprises et progression.
struct AccueilVue: View {
    @Environment(\.dynamicTypeSize) private var taille
    @ScaledMetric(relativeTo: .subheadline) private var largeurSymbole = 24.0
    @Environment(Navigateur.self) private var nav
    @State private var seance: [EtapeSeance]?
    @State private var sauvegardee: SessionPartie.Sauvegarde?
    @State private var feuille: Feuille?
    private enum Feuille: String, Identifiable { case progres, reglages, rapport; var id: String { rawValue } }

    var body: some View {
        let m = Magasin.commun, d = Profil.commun.d, jour = m.jours[Date.now.numeroDeJour]
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    entete(d)
                    if let s = sauvegardee {
                        Button { nav.ouvrir(.reprise) } label: {
                            Carte { LigneAcces(symbole: "play.fill", titre: Text("Reprendre la partie"), detail: Text("\(SessionPartie.adversaire(s.config)?.nom ?? String(localized: "Deux joueurs")) · coup \(s.partie.position.numeroCoup)"), couleur: Palette.letchi) }
                        }.buttonStyle(.plain)
                    }
                    if debute { premiersPas } else if experimente { outils }
                    carteSeance
                    if !debute { carteJour(m, d, jour) }
                    if rapportPret(m, d) {
                        Button { Profil.commun.d.dernierRapport = lundiDernier; feuille = .rapport } label: { Carte { LigneAcces(symbole: "doc.text", titre: Text("Ton rapport de la semaine"), detail: Text("Bilan, objectif et programme"), couleur: Palette.curcuma) } }.buttonStyle(.plain).accessibilityIdentifier("rapport-accueil")
                    }
                    if !debute { conseils(m) }
                    Carte {
                        if !debute, let l = Parcours.prochaine {
                            Button { nav.ouvrir(.lecon(l.id)) } label: { LigneAcces(symbole: "graduationcap", titre: Text(verbatim: l.titre), detail: Text("Leçon suivante · \(l.niveau.nom)")) }
                            Divider()
                        }
                        Button { nav.ouvrir(.session(.jour)) } label: { LigneAcces(symbole: "calendar", titre: Text("Puzzle du jour"), detail: Text(d.dernierPuzzleDuJour == Date.now.numeroDeJour ? "Fait aujourd'hui" : "Une position par jour"), couleur: Palette.curcuma) }
                        Divider()
                        Button { nav.ouvrir(.coach(.init())) } label: { LigneAcces(symbole: "bubble.left.and.text.bubble.right", titre: Text("Mon Coach"), detail: Text("Pose tes questions sur les échecs ou tes progrès")) }.accessibilityIdentifier("coach-accueil")
                        if !experimente {
                            Divider()
                            Button { nav.onglet = .jouer } label: { LigneAcces(symbole: "checkerboard.rectangle", titre: Text("Jouer une partie"), detail: Text("Douze adversaires, Stockfish ou à deux")) }
                        }
                    }.buttonStyle(.plain)
                }
                .padding(16)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .fondIle()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Progrès", systemImage: "chart.bar") { feuille = .progres }.accessibilityIdentifier("progres") }
                ToolbarItem(placement: .topBarTrailing) { Button("Réglages", systemImage: "gearshape") { feuille = .reglages }.accessibilityIdentifier("reglages") }
            }
            .onAppear { sauvegardee = SessionPartie.sauvegardee() }
            .task(id: SuiviJoueur.commun.signature) { await SuiviJoueur.commun.actualiser() }
            .onChange(of: nav.demandeSeance, initial: true) {
                guard nav.demandeSeance else { return }
                nav.demandeSeance = false; feuille = nil; if seance == nil { seance = etapesDuJour }
            }
            .sheet(item: $feuille) { f in
                switch f {
                case .progres: ProgresVue()
                case .reglages: ReglagesVue()
                case .rapport: NavigationStack { RapportVue(decalage: -1) { feuille = nil; nav.ouvrir($0) }.toolbar { Button("Fermer") { feuille = nil } } }
                }
            }
            .fullScreenCover(isPresented: .init(get: { seance != nil }, set: { if !$0 { seance = nil } })) { SeanceVue(etapes: seance ?? []) }
        }
    }

    // MARK: Adapté au joueur

    /// Rien n'a encore été fait : la première leçon passe devant.
    private var debute: Bool { let m = Magasin.commun; return Profil.commun.d.niveauOuvert == 1 && m.lecons.isEmpty && m.parties.isEmpty && m.puzzles.isEmpty }
    private var experimente: Bool { Profil.commun.d.niveauOuvert >= 4 || (Profil.commun.d.jeu.classement >= 1400 && !Profil.commun.d.jeu.estProvisoire) }

    private func entete(_ d: Profil.Donnees) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("KazÉchecs").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre).accessibilityAddTraits(.isHeader)
            Frise()
            VStack(alignment: .leading, spacing: 2) {
                Text(salutation).font(.title3.weight(.semibold)).foregroundStyle(Palette.encre)
                Text("Niveau \(NiveauParcours(rawValue: d.niveauOuvert)?.nom ?? "") · classement \(Int(d.jeu.classement))\(d.jeu.estProvisoire ? String(localized: ", encore provisoire") : "")").font(.subheadline).foregroundStyle(Palette.encreDouce)
            }.accessibilityElement(children: .combine).accessibilityIdentifier("salutation")
        }
    }
    private var lundiDernier: String { RapportHebdo.semaine(.now, decalage: -1).lowerBound.jourISO }
    /// La semaine écoulée contient de l'activité, et son rapport n'a pas encore été ouvert.
    private func rapportPret(_ m: Magasin, _ d: Profil.Donnees) -> Bool {
        guard d.dernierRapport != lundiDernier else { return false }
        let s = RapportHebdo.semaine(.now, decalage: -1)
        return m.jours.values.contains { s.contains($0.date) && $0.puzzles + $0.lecons + $0.parties > 0 }
    }
    private var salutation: LocalizedStringKey {
        switch Calendar.current.component(.hour, from: .now) { case 5..<18: "Bonjour, prêt à t'entraîner ?"; default: "Bonsoir, une petite séance ?" }
    }
    private var premiersPas: some View {
        Carte {
            TitreSection("Tes premiers pas")
            if let l = Parcours.prochaine {
                Text("Commence par cette leçon : quelques minutes, puis tu joues.")
                Button { nav.ouvrir(.lecon(l.id)) } label: { Text(verbatim: l.titre) }.buttonStyle(.principal).accessibilityIdentifier("premiere-lecon")
            }
            Button("Tu connais déjà les règles ? Passe le test") { nav.ouvrir(.placement) }.buttonStyle(.secondaire)
        }
    }
    private var outils: some View {
        let pile = taille.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return pile {
            outil("checkerboard.rectangle", "Jouer") { nav.onglet = .jouer }
            outil("magnifyingglass", "Analyser") { nav.ouvrir(.libre(nil)) }
            outil("square.and.arrow.down", "Importer") { nav.ouvrir(.importer) }
        }
    }
    private func outil(_ s: String, _ t: LocalizedStringKey, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            VStack(spacing: 6) { Image(systemName: s).font(.title3).foregroundStyle(Palette.lagon); Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.encre) }
                .frame(maxWidth: .infinity, minHeight: 68).background(Palette.carte, in: .rect(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.trait) }
        }.buttonStyle(.plain)
    }
    private func carteJour(_ m: Magasin, _ d: Profil.Donnees, _ jour: JourActif?) -> some View {
        Carte {
            // Très grand texte : une ligne par chiffre, sans rien réduire ni couper.
            let pile = taille.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout())
            pile {
                chiffre("\(m.serie)", m.serie > 1 ? "jours d'affilée" : "jour d'affilée", "flame")
                Divider()
                let faits = jour?.puzzles ?? 0
                // Objectif atteint : le nombre seul, « 12/5 » n'aurait pas de sens.
                chiffre(faits >= d.objectifPuzzles ? "\(faits)" : "\(faits)/\(d.objectifPuzzles)", "puzzles aujourd'hui", faits >= d.objectifPuzzles ? "checkmark.circle" : "puzzlepiece")
                Divider()
                chiffre("\(m.cartesDues().count)", "à réviser", "arrow.counterclockwise")
            }
            BarreProgression(valeur: Double(jour?.puzzles ?? 0) / Double(max(1, d.objectifPuzzles)), couleur: Palette.fougere)
        }
    }
    /// Point faible et parties à regarder : affichés seulement s'ils reposent sur des données.
    @ViewBuilder private func conseils(_ m: Magasin) -> some View {
        let habitude = SuiviJoueur.commun.habitudes.first(where: \.estRecurrente), faible = habitude == nil ? Planificateur.pointFaible(EtatJoueur.actuel.themes) : nil
        let aAnalyser = m.parties.first { $0.bilan == nil && $0.nombreDeCoups >= 8 && $0.camp != nil }, analysee = m.parties.first { $0.bilan != nil && $0.camp != nil }
        if habitude != nil || faible != nil || aAnalyser != nil || analysee != nil {
            Carte {
                if let h = habitude {
                    Button { nav.ouvrir(.faiblesse(h.faiblesse)) } label: { LigneAcces(symbole: "scope", titre: Text(verbatim: h.faiblesse.nom), detail: Text("Revient dans \(h.parties) parties sur \(h.surParties)"), couleur: Palette.letchi) }
                }
                if let f = faible, let nom = ThemesPuzzles.noms[f.theme] {
                    Button { nav.ouvrir(.session(.theme(f.theme))) } label: { LigneAcces(symbole: "scope", titre: Text("À travailler : \(nom.lowercased())"), detail: Text("Réussis récemment : \(f.reussis) sur \(f.total)"), couleur: Palette.letchi) }
                }
                if let p = aAnalyser {
                    if habitude != nil || faible != nil { Divider() }
                    Button { nav.ouvrir(.bilan(p.id)) } label: { LigneAcces(symbole: "chart.xyaxis.line", titre: Text("Analyser ta dernière partie"), detail: Text(verbatim: p.titre)) }
                } else if let p = analysee {
                    if habitude != nil || faible != nil { Divider() }
                    Button { nav.ouvrir(.bilan(p.id)) } label: { LigneAcces(symbole: "chart.xyaxis.line", titre: Text("Ton dernier bilan"), detail: Text(verbatim: p.titre)) }
                }
            }.buttonStyle(.plain)
        }
    }
    private func chiffre(_ v: String, _ t: LocalizedStringKey, _ s: String) -> some View {
        let grand = taille.isAccessibilitySize
        let pile = grand ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 3))
        return pile {
            Label { Text(verbatim: v).font(.title2.bold().monospacedDigit()) } icon: { Image(systemName: s).foregroundStyle(Palette.curcuma).imageScale(.small) }.labelStyle(.titleAndIcon)
            Text(t).font(.caption).foregroundStyle(Palette.encreDouce).multilineTextAlignment(grand ? .leading : .center)
        }.frame(maxWidth: .infinity, alignment: grand ? .leading : .center).accessibilityElement(children: .combine)
    }
    private var minutesSeance: Int { let b = Profil.commun.d.dureeSeance; return Planificateur.durees.min { abs($0 - b) < abs($1 - b) } ?? 20 }
    private var etapesDuJour: [EtapeSeance] { Planificateur.composer(minutes: minutesSeance, etat: .actuel) }
    private var carteSeance: some View {
        let minutes = minutesSeance, l = etapesDuJour
        return Carte {
            HStack { TitreSection("Ta séance"); Spacer()
                Picker("Durée", selection: .init(get: { minutes }, set: { Profil.commun.d.dureeSeance = $0 })) { ForEach(Planificateur.durees, id: \.self) { Text("\($0) min").tag($0) } }.pickerStyle(.menu).labelsHidden().accessibilityIdentifier("duree-seance")
            }
            ForEach(l) { e in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: e.symbole).foregroundStyle(Palette.lagon).frame(width: largeurSymbole).accessibilityHidden(true)
                    Text(verbatim: e.titre)
                }.font(.subheadline)
            }
            // Débutant : une seule action mise en avant, la première leçon.
            let lancer = Button("Commencer la séance") { seance = l }.accessibilityIdentifier("seance")
            if debute { lancer.buttonStyle(.secondaire) } else { lancer.buttonStyle(.principal) }
        }
    }
}

extension EtatJoueur {
    /// Photographie de la progression au moment de composer la séance.
    static var actuel: EtatJoueur {
        let m = Magasin.commun
        var e = EtatJoueur()
        e.themes = m.bilansThemes.filter { ThemesPuzzles.noms[$0.theme] != nil && !["opening", "middlegame", "endgame"].contains($0.theme) }
        for c in m.cartesDues() {
            switch c.sujet { case .puzzle: e.puzzlesDus += 1; case .erreur: e.erreursDues += 1; case .ouverture: e.ouverturesDues += 1; case .lecon(let id): if Contenus.lecon(id) != nil { e.leconsDues.append(id) } }
        }
        e.prochaineLecon = Parcours.prochaine?.id
        e.leconsDesThemes = ThemesPuzzles.lecons.filter { m.lecons[$0.value] == nil && Contenus.lecon($0.value).map { Parcours.ouvert($0.niveau) } == true }
        e.finale = Contenus.finales.min { a, b in
            let x = m.finales[a.id], y = m.finales[b.id]
            return (x?.suite ?? 0, x?.reussites ?? 0, x?.essais ?? 0) < (y?.suite ?? 0, y?.reussites ?? 0, y?.essais ?? 0)
        }?.id
        let b = m.parties.prefix(20).compactMap { p in p.camp.flatMap { c in p.bilan.map { ($0.perteMoyenne(.finale, c), $0.perteMoyenne(.milieu, c)) } } }
        let f = b.compactMap(\.0), mi = b.compactMap(\.1)
        if f.count >= 3, !mi.isEmpty { e.finaleFaible = f.reduce(0, +) / Double(f.count) > 1.3 * mi.reduce(0, +) / Double(mi.count) }
        e.cibles = SuiviJoueur.commun.cibles; e.objectif = Profil.commun.d.objectif; e.jour = Date.now.numeroDeJour
        return e
    }
}

extension EtapeSeance {
    var titre: String {
        switch self {
        case .revision(let n): String(localized: "Revoir \(n) puzzles")
        case .erreurs(let n): String(localized: "Rejouer \(n) erreurs de tes parties")
        case .ouvertures(let n): String(localized: "Réviser \(n) lignes d'ouverture")
        case .lecon(let id): String(localized: "Leçon : \(Contenus.lecon(id)?.titre ?? "")")
        case .revoirLecon(let id): String(localized: "Revoir la leçon : \(Contenus.lecon(id)?.titre ?? "")")
        case .puzzles(let n, let t): t.flatMap { ThemesPuzzles.noms[$0] }.map { String(localized: "\(n) puzzles : \($0.lowercased())") } ?? String(localized: "\(n) puzzles à ton niveau")
        case .finale(let id): String(localized: "Finale : \(Contenus.finales.first { $0.id == id }?.nom ?? "")")
        case .partie(let m): String(localized: "Une partie rapide (\(m) min)")
        }
    }
    var symbole: String {
        switch self { case .revision: "arrow.counterclockwise"; case .erreurs: "figure.walk.motion"; case .ouvertures: "book"; case .lecon: "graduationcap"; case .revoirLecon: "checkmark.seal"; case .puzzles: "puzzlepiece"; case .finale: "flag.checkered"; case .partie: "checkerboard.rectangle" }
    }
}

/// Enchaîne les étapes de la séance.
struct SeanceVue: View {
    @State var etapes: [EtapeSeance]
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav
    @State private var rang = 0
    var body: some View {
        NavigationStack {
            Group {
                if rang < etapes.count { etape(etapes[rang]).id(rang) } else { fin }
            }
            .fondIle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Quitter") { fermer() }.accessibilityIdentifier("quitter-seance") }
                if rang < etapes.count { ToolbarItem(placement: .primaryAction) { Button("Passer") { suivante() } } }
            }
            .safeAreaInset(edge: .bottom) {
                if rang < etapes.count {
                    VStack(spacing: 4) { BarreProgression(valeur: Double(rang) / Double(etapes.count)); Text("Étape \(rang + 1) sur \(etapes.count) · \(etapes[rang].titre)").font(.caption).foregroundStyle(Palette.encreDouce).lineLimit(1) }
                        .padding(.horizontal, 16).padding(.vertical, 6).background(Palette.fond)
                }
            }
        }
        .compterLeTemps()
    }
    private func suivante() { rang += 1 }
    @ViewBuilder private func etape(_ e: EtapeSeance) -> some View {
        switch e {
        case .revision(let n): HotePuzzles(mode: .revision, objectif: n) { _, _ in suivante() }
        case .erreurs(let n): ErreursVue(filtre: .init(dues: true), objectif: n) { _, _ in suivante() }
        case .ouvertures(let n): RevisionOuverturesVue(maximum: n, surFin: suivante)
        case .lecon(let id): if let l = Contenus.lecon(id) { LeconVue(lecon: l, surFin: suivante) }
        case .revoirLecon(let id): if let l = Contenus.lecon(id) { ValidationVue(lecon: l, revision: true, surFin: suivante) }
        case .puzzles(let n, let t): HotePuzzles(mode: t.map { .theme($0) } ?? .adaptatif, objectif: n) { ok, ko in
                // Thème mal réussi : la leçon correspondante s'intercale.
                etapes = Planificateur.adapter(etapes, apres: rang, reussis: ok, rates: ko, lecon: t.flatMap { ThemesPuzzles.lecons[$0] })
                suivante()
            }
        case .finale(let id): if let f = Contenus.finales.first(where: { $0.id == id }) { FinaleVue(finale: f, surFin: suivante) }
        case .partie: partie
        }
    }
    private var partie: some View {
        let cible = Double(Profil.commun.elo), a = Adversaire.tous.min { abs(Double($0.niveau) - cible) < abs(Double($1.niveau) - cible) }!
        return ScrollView {
            Carte {
                HStack(spacing: 14) { Portrait(symbole: a.symbole, niveau: a.niveau, taille: 60); VStack(alignment: .leading) { Text(verbatim: a.nom).font(.title2.bold()).fontDesign(.serif); Text(verbatim: a.accroche).foregroundStyle(Palette.encreDouce) } }
                Text("Pour finir, une partie à ton niveau : elle clôt la séance.")
                Button("Affronter \(a.nom)") { fermer(); nav.ouvrir(.config(a.id)) }.buttonStyle(.principal)
            }.padding(16)
        }
    }
    private var fin: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "sun.horizon.fill").font(.system(size: 64)).foregroundStyle(Palette.curcuma).accessibilityHidden(true)
            Text("Séance terminée").font(.largeTitle.bold()).fontDesign(.serif)
            Text(Magasin.commun.serie > 1 ? "\(Magasin.commun.serie) jours d'affilée. À demain !" : "Beau travail. À demain !").foregroundStyle(Palette.encreDouce)
            Spacer()
            Button("Terminer") { fermer() }.buttonStyle(.principal).padding(16)
        }.frame(maxWidth: .infinity)
    }
}
