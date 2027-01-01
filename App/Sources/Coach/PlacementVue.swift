import Contenus
import Progression
import ReglesEchecs
import SwiftUI

/// Résultat du test, conservé dans le profil.
nonisolated struct PlacementFait: Codable, Equatable {
    var date: Date
    var niveau: Double
    /// Incertitude restante, en points de l'échelle de l'app.
    var ecart: Double
    var confiance: Double
    var reponses: Int
    /// Domaine → réussies, posées.
    var domaines: [String: [Int]]

    var parcours: NiveauParcours { NiveauParcours(rawValue: min(6, max(1, Int(((niveau - 200) / 300).rounded())))) ?? .decouverte }
}

/// Test de placement adaptatif : quelques questions sur le joueur, puis 10 à 25 exercices.
struct PlacementVue: View {
    var surFin: (() -> Void)?
    private enum Etape: Equatable { case intro, questions, attente, exercice, resultat }
    /// Expérience déclarée : simple point de départ du test.
    private enum Experience: Double, CaseIterable, Identifiable {
        case regles = 600, parfois = 900, souvent = 1250, club = 1600
        var id: Double { rawValue }
        var nom: LocalizedStringKey { switch self { case .regles: "Je connais à peine les règles"; case .parfois: "Je joue de temps en temps"; case .souvent: "Je joue souvent"; case .club: "Je joue en club ou en tournoi" } }
    }
    @Environment(\.dismiss) private var fermer
    @State private var etape = Etape.intro
    @State private var experience = Experience.parfois
    @State private var objectif = Profil.commun.d.objectif ?? .apprendre
    @State private var minutes = Profil.commun.d.dureeSeance
    @State private var test = TestAdaptatif()
    @State private var question: QuestionPlacement?
    @State private var vues: Set<String> = []
    @State private var domaines: [String: [Int]] = [:]

    var body: some View {
        Group {
            switch etape {
            case .intro: intro
            case .questions: questions
            case .attente: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .exercice: if let q = question { exercice(q) }
            case .resultat: if let r = Profil.commun.d.placement { resultat(r) }
            }
        }
        .fondIle().compterLeTemps().navigationTitle("Placement").navigationBarTitleDisplayMode(.inline)
    }

    private var intro: some View {
        ScrollView {
            Carte {
                TitreSection("Test de placement")
                Text("Trois questions sur toi, puis de 10 à 25 exercices. La difficulté suit tes réponses, et le test s'arrête dès qu'il en sait assez.")
                Text("Seul le premier essai compte. Si tu ne sais pas, passe : c'est utile aussi.").foregroundStyle(Palette.encreDouce)
                if let p = Profil.commun.d.placement { Text("Dernier test : environ \(Int(p.niveau.rounded())), le \(p.date.formatted(date: .abbreviated, time: .omitted)).").font(.subheadline).foregroundStyle(Palette.encreDouce) }
                Button("Commencer") { etape = .questions }.buttonStyle(.principal).accessibilityIdentifier("commencer-test")
            }.padding(16)
        }
    }
    private var questions: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                groupe("Ton expérience") { ForEach(Experience.allCases) { e in option(Text(e.nom), experience == e) { experience = e } } }
                groupe("Ton objectif") { ForEach(ObjectifJoueur.allCases) { o in option(Text(verbatim: o.nom), objectif == o) { objectif = o } } }
                Carte {
                    TitreSection("Ton temps par jour")
                    Picker("Temps par jour", selection: $minutes) { ForEach(Planificateur.durees, id: \.self) { Text("\($0) min").tag($0) } }.pickerStyle(.menu).labelsHidden()
                    Text("Tu pourras le changer sur l'accueil.").font(.footnote).foregroundStyle(Palette.encreDouce)
                }
                Button("Passer aux exercices") { commencer() }.buttonStyle(.principal).accessibilityIdentifier("passer-exercices")
            }.padding(16)
        }
    }
    private func groupe(_ t: LocalizedStringKey, @ViewBuilder _ c: () -> some View) -> some View { Carte { TitreSection(t); c() } }
    private func option(_ t: Text, _ choisie: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack { Image(systemName: choisie ? "largecircle.fill.circle" : "circle").foregroundStyle(Palette.lagon).accessibilityHidden(true); t.foregroundStyle(Palette.encre).multilineTextAlignment(.leading); Spacer(minLength: 0) }.frame(minHeight: 44).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(choisie ? .isSelected : [])
    }
    private func exercice(_ q: QuestionPlacement) -> some View {
        VStack(spacing: 6) {
            BarreProgression(valeur: Double(test.reponses) / Double(max(TestAdaptatif.minimum, test.reponses + 1))).padding(.horizontal, 14)
            ExerciceVue(exercice: q.exercice, numero: test.reponses + 1, total: TestAdaptatif.maximum, test: q.domaine.nom) { ok in repondre(q, ok) }.id(q.cle)
        }
    }

    private func commencer() {
        Profil.commun.d.objectif = objectif; Profil.commun.d.dureeSeance = minutes
        test = TestAdaptatif(attendu: experience.rawValue); vues = Set(Magasin.commun.puzzles.suffix(3000).map(\.puzzle)); domaines = [:]
        poser()
    }
    private func poser() {
        etape = .attente
        let s = DomainePlacement.suite(debutant: experience == .regles), d = s[test.reponses % s.count], cible = test.cible, exclus = vues
        // Les finales alternent technique (leçons) et calcul (puzzles).
        let puzzle = !d.themes.isEmpty && (d.lecons.isEmpty || test.reponses / s.count % 2 == 1), theme = d.themes.randomElement()
        Task {
            var q: QuestionPlacement?
            if puzzle, let b = Bases.puzzles, let p = try? await b.tirer(autour: Int(cible), theme: theme, exclus: exclus) { q = QuestionPlacement(domaine: d, puzzle: p) }
            // Parmi les plus proches de la difficulté visée, une au hasard : le test change d'une fois à l'autre.
            if q == nil { q = QuestionPlacement.lecons(d, autour: cible, exclus: exclus).prefix(4).randomElement() }
            if q == nil, let b = Bases.puzzles, let p = try? await b.tirer(autour: Int(cible), exclus: exclus) { q = QuestionPlacement(domaine: .tactique, puzzle: p) }
            guard let q else { terminer(); return }
            question = q; vues.insert(q.cle); etape = .exercice
        }
    }
    private func repondre(_ q: QuestionPlacement, _ ok: Bool) {
        test.noter(difficulte: q.difficulte, juste: ok, hasard: q.hasard)
        var d = domaines[q.domaine.rawValue] ?? [0, 0]; d[0] += ok ? 1 : 0; d[1] += 1; domaines[q.domaine.rawValue] = d
        if let p = q.puzzle {
            // Une réponse réelle : elle compte aussi dans le profil de compétences.
            Task { let t = ((try? await Bases.puzzles?.themes(de: p)) ?? []).filter { ThemesPuzzles.noms[$0] != nil }; Magasin.commun.enregistrer(PuzzleFait(puzzle: p.id, classement: p.classement, reussi: ok, themes: t, mode: "placement")) }
        }
        if test.termine { terminer() } else { poser() }
    }
    private func terminer() {
        let r = PlacementFait(date: .now, niveau: test.niveau, ecart: test.ecart, confiance: test.confiance, reponses: test.reponses, domaines: domaines)
        let p = Profil.commun
        p.d.placement = r
        p.d.niveauOuvert = max(p.d.niveauOuvert, r.parcours.rawValue)
        // Un classement déjà établi par des parties ou des puzzles ne bouge pas.
        if p.d.puzzles.estProvisoire { p.d.puzzles = Glicko2(classement: r.niveau, deviation: max(150, r.ecart)) }
        if p.d.jeu.estProvisoire { p.d.jeu = Glicko2(classement: r.niveau, deviation: 300) }
        Retours.commun.jouer(.victoire)
        etape = .resultat
    }

    private func resultat(_ r: PlacementFait) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Carte {
                    Text("Ton niveau : \(r.parcours.nom)").font(.title.bold()).fontDesign(.serif).accessibilityIdentifier("resultat-test")
                    Text(verbatim: r.parcours.resume)
                    // Tout raté ou tout réussi : le test ne donne qu'une borne.
                    let v = r.domaines.values.filter { $0.count == 2 }, justes = v.reduce(0) { $0 + $1[0] }, posees = v.reduce(0) { $0 + $1[1] }
                    if justes == 0 || justes == posees {
                        Text(justes == 0 ? "Estimation : au plus \(Int((r.niveau + r.ecart).rounded()))." : "Estimation : au moins \(Int((r.niveau - r.ecart).rounded())).").font(.headline)
                        Text("Toutes tes réponses vont dans le même sens : tes prochains puzzles préciseront ton niveau.").font(.subheadline)
                    } else {
                        Text("Estimation : \(Int(r.niveau.rounded())), à \(Int(r.ecart.rounded())) points près.").font(.headline)
                        HStack { Text("Confiance"); BarreProgression(valeur: r.confiance); Text(r.confiance, format: .percent.precision(.fractionLength(0))).monospacedDigit() }.font(.subheadline)
                    }
                    Text("Repère pédagogique propre à l'app. Ce n'est pas un classement Elo officiel.").font(.footnote).foregroundStyle(Palette.encreDouce)
                }
                Carte {
                    TitreSection("Par domaine")
                    ForEach(DomainePlacement.allCases) { d in
                        if let v = r.domaines[d.rawValue], v.count == 2, v[1] > 0 {
                            HStack { Text(verbatim: d.nom); Spacer(); Text(verbatim: "\(v[0])/\(v[1])").monospacedDigit().foregroundStyle(Palette.encreDouce) }.accessibilityElement(children: .combine)
                        }
                    }
                    Text("Quelques questions par domaine : une indication, pas une note. Ton profil s'affinera avec tes parties.").font(.footnote).foregroundStyle(Palette.encreDouce)
                }
                Text("Les niveaux précédents restent ouverts. Tu peux repasser le test quand tu veux.").foregroundStyle(Palette.encreDouce)
                Button("Continuer") { if let surFin { surFin() } else { fermer() } }.buttonStyle(.principal).accessibilityIdentifier("finir-test")
            }.padding(16)
        }
    }
}
