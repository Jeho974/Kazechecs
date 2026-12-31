import Contenus
import Progression
import ReglesEchecs
import SwiftUI

/// Règles d'ouverture des leçons.
enum Parcours {
    static func faite(_ l: Lecon) -> Bool { Magasin.commun.lecons[l.id] != nil }
    static func avancement(_ n: NiveauParcours) -> Double {
        let l = Contenus.lecons(n)
        return Double(l.count(where: faite)) / Double(max(1, l.count))
    }
    /// Un niveau s'ouvre par le test de placement ou quand assez de leçons du précédent sont terminées.
    static func ouvert(_ n: NiveauParcours) -> Bool {
        n.rawValue <= Profil.commun.d.niveauOuvert || NiveauParcours(rawValue: n.rawValue - 1).map { restantes($0) == 0 && ouvert($0) } ?? true
    }
    /// Leçons encore à terminer pour ouvrir la suite : 70 % des leçons d'origine. Celles ajoutées par une mise à jour ne referment jamais un niveau.
    static func restantes(_ n: NiveauParcours) -> Int {
        let l = Contenus.lecons(n), voulues = Double(l.count { !$0.estComplement }) * 0.7
        return max(0, Int(voulues.rounded(.up)) - l.count(where: faite))
    }
    static func validee(_ l: Lecon) -> Bool { Magasin.commun.lecons[l.id]?.valide != nil }
    /// Leçons validées dont la révision est due.
    static var dues: [Lecon] { Magasin.commun.cartesDues().compactMap { if case .lecon(let id) = $0.sujet { Contenus.lecon(id) } else { nil } } }
    static var prochaine: Lecon? {
        let ouverts = NiveauParcours.allCases.filter(ouvert)
        // Le niveau en cours d'abord, puis ce qui reste avant lui.
        let courant = ouverts.filter { $0.rawValue >= Profil.commun.d.niveauOuvert } + ouverts.filter { $0.rawValue < Profil.commun.d.niveauOuvert }.reversed()
        return courant.lazy.compactMap { Contenus.lecons($0).first { !faite($0) } }.first
    }
}

struct ApprendreVue: View {
    @Environment(Navigateur.self) private var nav
    @State private var deplie: NiveauParcours?
    var body: some View {
        @Bindable var nav = nav
        NavigationStack(path: $nav.apprendre) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let l = Parcours.prochaine {
                        Carte {
                            Text("Prochaine leçon").font(.subheadline).foregroundStyle(Palette.encreDouce)
                            Text(verbatim: l.titre).font(.title2.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                            Text(verbatim: l.objectif)
                            Button("Commencer la leçon") { nav.apprendre.append(.lecon(l.id)) }.buttonStyle(.principal).accessibilityIdentifier("lecon-suivante")
                        }
                    }
                    Carte {
                        acces("person.text.rectangle", "Mon profil", "Tes points forts et tes priorités", .profil).accessibilityIdentifier("profil")
                        Divider()
                        acces("repeat", "Erreurs récurrentes", "Ce qui revient dans tes parties", .habitudes)
                    }
                    let dues = Parcours.dues
                    if !dues.isEmpty { Carte { acces("checkmark.seal", "Leçons à revoir", "\(dues.count) leçons à entretenir", .revisionLecons).accessibilityIdentifier("revision-lecons") } }
                    TitreSection("Le parcours")
                    ForEach(NiveauParcours.allCases) { niveau($0) }
                    Button(Profil.commun.d.placement == nil ? "Passer le test de placement" : "Repasser le test de placement") { nav.apprendre.append(.placement) }.buttonStyle(.secondaire).accessibilityIdentifier("placement")
                    TitreSection("S'entraîner")
                    Carte {
                        acces("flag.checkered", "Finales", "\(Contenus.finales.count) finales à jouer contre Stockfish", .finales).accessibilityIdentifier("acces-finales")
                        Divider()
                        acces("book", "Ouvertures", "\(Contenus.ouvertures.count) familles, pièges et répertoire", .ouvertures).accessibilityIdentifier("acces-ouvertures")
                        Divider()
                        acces("eye", "Vision", "Cases, couleurs, cavalier, à l'aveugle", .vision)
                        Divider()
                        acces("trophy", "Parties célèbres", "\(Contenus.celebres.count) chefs-d'œuvre commentés", .celebres).accessibilityIdentifier("acces-celebres")
                        Divider()
                        acces("character.book.closed", "Glossaire", "\(Contenus.glossaire.count) termes expliqués", .glossaire(nil))
                    }
                }
                .padding(16)
            }
            .fondIle()
            .navigationTitle("Apprendre")
            .onAppear { if deplie == nil { deplie = Parcours.prochaine?.niveau ?? .decouverte } }
            .navigationDestination(for: RouteApprendre.self) { destinationApprendre($0) }
        }
    }
    private func acces(_ s: String, _ t: LocalizedStringKey, _ d: LocalizedStringKey, _ r: RouteApprendre) -> some View {
        Button { nav.apprendre.append(r) } label: { LigneAcces(symbole: s, titre: Text(t), detail: Text(d)) }.buttonStyle(.plain)
    }
    private func niveau(_ n: NiveauParcours) -> some View {
        let ouvert = Parcours.ouvert(n), l = Contenus.lecons(n), a = Parcours.avancement(n)
        return Carte {
            Button { withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .snappy) { deplie = deplie == n ? nil : n } } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(verbatim: "\(n.rawValue)").font(.title2.bold()).fontDesign(.serif).foregroundStyle(ouvert ? Palette.surLagon : Palette.encreDouce)
                            .frame(width: 40, height: 40).background(ouvert ? Palette.lagon : Palette.trait, in: .circle)
                        VStack(alignment: .leading) {
                            Text(verbatim: n.nom).font(.headline).foregroundStyle(Palette.encre)
                            Text(verbatim: n.resume).font(.footnote).foregroundStyle(Palette.encreDouce).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: ouvert ? (deplie == n ? "chevron.up" : "chevron.down") : "lock.fill").foregroundStyle(Palette.encreDouce).accessibilityLabel(ouvert ? "" : "Verrouillé")
                    }
                    BarreProgression(valeur: a)
                }.contentShape(.rect)
            }
            .buttonStyle(.plain)
            if deplie == n {
                if !ouvert { Text("Termine encore des leçons du niveau précédent, ou passe le test de placement pour l'ouvrir.").font(.footnote).foregroundStyle(Palette.encreDouce) }
                ForEach(l) { c in
                    Divider()
                    Button { nav.apprendre.append(.lecon(c.id)) } label: {
                        HStack {
                            let valide = Parcours.validee(c)
                            Image(systemName: valide ? "checkmark.seal.fill" : Parcours.faite(c) ? "checkmark.circle.fill" : "circle").foregroundStyle(Parcours.faite(c) ? Palette.fougere : Palette.encreDouce).accessibilityLabel(valide ? "Validée" : Parcours.faite(c) ? "Terminée" : "À faire")
                            Text(verbatim: c.titre).foregroundStyle(ouvert ? Palette.encre : Palette.encreDouce).multilineTextAlignment(.leading)
                            Spacer()
                            if let s = Magasin.commun.lecons[c.id]?.score { Text(s, format: .percent.precision(.fractionLength(0))).font(.footnote.monospacedDigit()).foregroundStyle(Palette.encreDouce) }
                        }
                        .frame(minHeight: 40).contentShape(.rect)
                    }
                    .buttonStyle(.plain).disabled(!ouvert).accessibilityIdentifier("lecon-\(c.id)")
                }
            }
        }
    }
}

@ViewBuilder func destinationApprendre(_ r: RouteApprendre) -> some View {
    switch r {
    case .lecon(let id): if let l = Contenus.lecon(id) { LeconVue(lecon: l) }
    case .validation(let id): if let l = Contenus.lecon(id) { ValidationVue(lecon: l) }
    case .revisionLecons: RevisionLeconsVue()
    case .finales: FinalesVue()
    case .finale(let id): if let f = Contenus.finales.first(where: { $0.id == id }) { FinaleVue(finale: f) }
    case .ouvertures: OuverturesVue()
    case .ouverture(let id): if let o = Contenus.ouvertures.first(where: { $0.id == id }) { OuvertureVue(o: o) }
    case .arbre(let id): if let o = Contenus.ouvertures.first(where: { $0.id == id }) { ArbreOuvertureVue(o: o) }
    case .repertoire: RepertoireVue()
    case .revisionOuvertures: RevisionOuverturesVue()
    case .celebres: CelebresVue()
    case .celebre(let id): if let p = Contenus.celebres.first(where: { $0.id == id }) { CelebreVue(p: p) }
    case .trouver(let id): if let p = Contenus.celebres.first(where: { $0.id == id }) { TrouverVue(p: p) }
    case .vision: VisionVue()
    case .glossaire(let t): GlossaireVue(recherche: t ?? "")
    case .placement: PlacementVue()
    case .profil: ProfilVue()
    case .competence(let c): CompetenceVue(competence: c)
    case .habitudes: HabitudesVue()
    case .faiblesse(let f): FaiblesseVue(faiblesse: f)
    }
}

// MARK: Leçon

struct LeconVue: View {
    let lecon: Lecon
    var surFin: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @Environment(Navigateur.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var animationsReduites
    private enum Etape: Hashable { case intro, demo, exercice(Int), fin, test }
    @State private var etape = Etape.intro
    @State private var rangDemo = 0
    @State private var lecture = false
    @State private var justes: Set<Int> = []

    var body: some View {
        VStack(spacing: 0) {
            if etape != .test { BarreProgression(valeur: avancement).padding(.horizontal, 16).padding(.vertical, 8) }
            switch etape {
            case .intro: intro
            case .demo: demo
            case .exercice(let i):
                ExerciceVue(exercice: lecon.exercices[i], numero: i + 1, total: lecon.exercices.count) { juste in
                    if juste { justes.insert(i) }
                    if i + 1 < lecon.exercices.count { etape = .exercice(i + 1) } else { terminer() }
                }.id(i)
            case .fin: fin
            case .test: ValidationVue(lecon: lecon, surFin: surFin, integree: true)
            }
        }
        .fondIle().compterLeTemps()
        .navigationTitle(lecon.titre).navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
    private var avancement: Double {
        let n = Double(lecon.exercices.count + 2)
        return switch etape { case .intro: 0; case .demo: 1 / n; case .exercice(let i): Double(i + 2) / n; case .fin, .test: 1 }
    }
    private func terminer() {
        Magasin.commun.terminer(lecon: lecon.id, score: Double(justes.count) / Double(lecon.exercices.count))
        Badges.verifier()
        Retours.commun.jouer(.victoire)
        etape = .fin
    }

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Pastille(texte: "\(lecon.niveau.nom)")
                Text(verbatim: lecon.titre).font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                Carte { Text("Objectif").font(.caption.bold()).foregroundStyle(Palette.encreDouce); Text(verbatim: lecon.objectif).font(.headline) }
                ForEach(lecon.explication, id: \.self) { Text(verbatim: $0).lineSpacing(3) }
                if !lecon.termes.isEmpty {
                    Enroulement { ForEach(lecon.termes, id: \.self) { TermeBouton(terme: $0) } }
                }
                Button("Voir la démonstration") { etape = .demo }.buttonStyle(.principal).accessibilityIdentifier("continuer")
                if Parcours.faite(lecon) { Button("Aller directement au test") { etape = .test }.buttonStyle(.secondaire).accessibilityIdentifier("test-direct") }
            }
            .padding(16)
        }
    }

    private var demo: some View {
        let d = lecon.demonstration, depart = (try? Position(fen: d.fen)) ?? .initiale
        let coups = d.etapes.compactMap { Coup(uci: $0.coup) }
        let p = coups.prefix(rangDemo).reduce(depart) { $0.apres($1) }
        return EcranEchiquier(espace: 12) {
            EchiquierVue(position: p, orientation: depart.trait, dernierCoup: rangDemo > 0 ? coups[rangDemo - 1] : nil,
                         marques: rangDemo > 0 && d.etapes[rangDemo - 1].faute == true ? [coups[rangDemo - 1].arrivee: .faux] : [:]).cadreEchiquier()
            Navigation(indice: .init(get: { rangDemo }, set: { lecture = false; rangDemo = $0 }), total: coups.count)
            ScrollView {
                VStack(spacing: 12) {
                    if rangDemo == 0 { Bulle(texte: Text(depart.trait == .blanc ? "Les Blancs jouent. Lance la démonstration ou avance coup par coup." : "Les Noirs jouent. Lance la démonstration ou avance coup par coup.")) }
                    else {
                        let e = d.etapes[rangDemo - 1]
                        Bulle(texte: Text(verbatim: e.texte), ton: e.faute == true ? .faux : .neutre)
                    }
                    if rangDemo < coups.count { Button(lecture ? "Pause" : "Lire la démonstration") { lecture.toggle() }.buttonStyle(.secondaire) }
                    Button("Passer aux exercices") { etape = .exercice(0) }.buttonStyle(.principal).accessibilityIdentifier("continuer")
                }.padding(.horizontal, 12)
            }
        }
        .task(id: lecture) {
            guard lecture else { return }
            while rangDemo < coups.count, !Task.isCancelled {
                Retours.commun.jouer(coups[rangDemo], dans: coups.prefix(rangDemo).reduce(depart) { $0.apres($1) })
                rangDemo += 1
                // Temps de lecture proportionnel au commentaire.
                try? await Task.sleep(for: .seconds(1.6 + Double(d.etapes[rangDemo - 1].texte.count) * 0.045))
            }
            lecture = false
        }
    }

    private var fin: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Leçon terminée").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
                Text("\(justes.count) exercices sur \(lecon.exercices.count) réussis du premier coup.").foregroundStyle(Palette.encreDouce)
                Carte {
                    Label("L'erreur fréquente", systemImage: "exclamationmark.triangle").font(.headline).foregroundStyle(Palette.curcuma)
                    Text(verbatim: lecon.erreurFrequente)
                }
                Carte {
                    TitreSection("À retenir")
                    ForEach(lecon.recapitulatif, id: \.self) { t in Label { Text(verbatim: t) } icon: { Image(systemName: "checkmark").foregroundStyle(Palette.fougere) } }
                }
                Carte {
                    Label(Parcours.validee(lecon) ? "Leçon déjà validée" : "Valide ta leçon", systemImage: "checkmark.seal").font(.headline).foregroundStyle(Palette.lagon)
                    Text(lecon.testInedit ? "Trois positions que tu n'as pas encore vues. Ensuite, la leçon reviendra au bon moment pour ne pas l'oublier." : "Trois questions de la leçon, sans aide. Ensuite, elle reviendra au bon moment pour ne pas l'oublier.").font(.subheadline)
                    Button("Passer le test") { etape = .test }.buttonStyle(.principal).accessibilityIdentifier("valider-lecon")
                }
                if let surFin { Button("Continuer la séance") { surFin() }.buttonStyle(.secondaire) }
                else {
                    if let n = Parcours.prochaine { Button("Leçon suivante : \(n.titre)") { nav.apprendre = [.lecon(n.id)] }.buttonStyle(.secondaire) }
                    Button("Retour au parcours") { fermer() }.buttonStyle(.secondaire).accessibilityIdentifier("retour-parcours")
                }
            }
            .padding(16)
        }
    }
}

struct TermeBouton: View {
    var terme: String
    @State private var ouvert = false
    var body: some View {
        Button { ouvert = true } label: { Pastille(texte: "\(terme)", symbole: "character.book.closed", couleur: Palette.curcuma) }
            .buttonStyle(.plain)
            .popover(isPresented: $ouvert) {
                VStack(alignment: .leading, spacing: 6) { Text(verbatim: terme).font(.headline); Text(verbatim: Contenus.terme(terme)?.definition ?? "").fixedSize(horizontal: false, vertical: true) }
                    .padding(16).frame(idealWidth: 300).presentationCompactAdaptation(.popover)
            }
    }
}

// MARK: Exercices

struct ExerciceVue: View {
    var exercice: Exercice
    var numero: Int
    var total: Int
    /// Nom du test en cours : un seul essai compte, et la leçon ne se termine pas ici.
    var test: String?
    /// `true` si réussi du premier coup.
    var suivant: (Bool) -> Void

    @State private var position: Position = .initiale
    @State private var rang = 0
    @State private var dernier: Coup?
    @State private var faute = false
    @State private var fini = false
    @State private var bloque = false
    @State private var message: (String, Bulle.Ton)?
    @State private var marques: [Case: Marque] = [:]
    @State private var fleche: Coup?
    @State private var choisi: Int?
    @State private var defi: DefiMoteur?

    private var camp: Couleur { exercice.position?.trait ?? .blanc }

    @ViewBuilder private var echiquier: some View {
        if let d = defi {
            EchiquierVue(position: d.partie.position, orientation: camp, dernierCoup: d.partie.coups.last, camps: camps, surCoup: { jouer($0) })
        } else if exercice.type == .cases {
            EchiquierVue(position: position, orientation: camp, marques: marques, surCase: { toucher($0) })
        } else if exercice.fen != nil {
            EchiquierVue(position: position, orientation: camp, dernierCoup: dernier, fleches: fleche.map { [Fleche($0)] } ?? [], marques: marques, camps: camps, surCoup: { jouer($0) })
        }
    }
    private var trouvees: Int { marques.values.count { $0 == .juste } }
    private var enonce: some View {
        VStack(alignment: .leading, spacing: 12) {
            (test.map { Text("Question \(numero) · \($0)") } ?? Text("Exercice \(numero) sur \(total)")).font(.caption.bold()).foregroundStyle(Palette.encreDouce)
            Text(verbatim: exercice.consigne).font(.headline).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("consigne")
            if exercice.type == .cases, !fini { Text("\(trouvees) cases trouvées sur \(exercice.casesAttendues.count)").font(.subheadline).foregroundStyle(Palette.encreDouce) }
            ForEach(Array((exercice.choix ?? []).enumerated()), id: \.offset) { i, t in choixVue(i, t) }
        }
    }
    @ViewBuilder private var suite: some View {
        if let d = defi { DefiEtat(d: d) }
        if let m = message { Bulle(texte: Text(verbatim: m.0), ton: m.1) }
        if fini {
            Bulle(texte: Text(verbatim: exercice.explication))
            Button(numero == total && test == nil ? "Terminer la leçon" : "Suivant") { suivant(!faute) }.buttonStyle(.principal).accessibilityIdentifier("suivant")
        } else {
            Button(test != nil ? "Je ne sais pas" : exercice.type == .jouer ? "Passer cet exercice" : "Voir la réponse") { montrer() }.buttonStyle(.secondaire).disabled(bloque).accessibilityIdentifier("reponse")
        }
    }

    var body: some View {
        EcranEchiquier(espace: 10) {
            echiquier.cadreEchiquier()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) { enonce; suite }.padding(.horizontal, 14).padding(.bottom, 16)
            }
        }
        .onAppear {
            if let p = exercice.position { position = p }
            if exercice.type == .jouer, defi == nil, let p = exercice.position { defi = DefiMoteur(p, objectif: exercice.objectif ?? .gain, coupsMax: exercice.coupsMax ?? 50) }
        }
        .onDisappear { defi?.arreter() }
        .onChange(of: defi?.issue) { _, i in
            if i == .reussi { Retours.commun.jouer(.juste); fini = true } else if i != nil { faute = true }
        }
    }
    private var camps: Set<Couleur> {
        if let d = defi { return d.camps }
        return exercice.type == .coup && !fini && !bloque ? [camp] : []
    }

    private func jouer(_ c: Coup) {
        if let d = defi { d.jouer(c); return }
        let s = exercice.coups
        guard exercice.type == .coup, rang < s.count, position.estLegal(c) else { return }
        fleche = nil
        let accepte = c == s[rang] || rang == 0 && (exercice.acceptes ?? []).contains(c.uci) || position.apres(c).estMat && s.count - rang <= 1
        guard accepte else {
            Retours.commun.jouer(.faux)
            faute = true; marques = [c.arrivee: .faux]
            message = (String(localized: "\(noter(c, dans: position)) n'est pas le meilleur. Essaie encore."), .faux)
            return
        }
        marques = [:]; message = nil
        appliquer(c)
        // Un autre bon coup termine l'exercice : la suite prévue ne s'applique plus.
        if c != s[rang] || rang + 1 >= s.count { gagner(); return }
        rang += 1; bloque = true
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            appliquer(s[rang]); rang += 1; bloque = false
        }
    }
    private func appliquer(_ c: Coup) { Retours.commun.jouer(c, dans: position); position = position.apres(c); dernier = c }
    private func gagner() {
        if let d = dernier { marques = [d.arrivee: .juste] }
        Retours.commun.jouer(.juste)
        message = (faute ? String(localized: "Trouvé !") : String(localized: "Exact !"), .juste)
        fini = true
    }
    private func toucher(_ c: Case) {
        guard !fini, marques[c] != .juste else { return }
        if exercice.casesAttendues.contains(c) {
            marques[c] = .juste
            Retours.commun.jouer(.coup)
            if trouvees == exercice.casesAttendues.count { Retours.commun.jouer(.juste); message = (String(localized: "Tout y est !"), .juste); fini = true }
        } else { marques[c] = .faux; faute = true; Retours.commun.jouer(.faux) }
    }
    private func choixVue(_ i: Int, _ t: String) -> some View {
        let bonne = exercice.bonne == i, revele = fini && bonne || choisi == i
        return Button {
            guard !fini else { return }
            choisi = i
            if bonne { fini = true; Retours.commun.jouer(.juste); message = (String(localized: "Exact !"), .juste) }
            else { faute = true; Retours.commun.jouer(.faux); message = (String(localized: "Pas tout à fait. Essaie encore."), .faux) }
        } label: {
            HStack {
                Text(verbatim: t).multilineTextAlignment(.leading).foregroundStyle(Palette.encre)
                Spacer()
                if revele { Image(systemName: bonne ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(bonne ? Palette.fougere : Palette.letchi).accessibilityLabel(bonne ? "Juste" : "Faux") }
            }
            .padding(14).background(Palette.carte, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(revele ? (bonne ? Palette.fougere : Palette.letchi) : Palette.trait, lineWidth: revele ? 2 : 1) }
        }
        .buttonStyle(.plain).accessibilityIdentifier("choix-\(i)")
    }
    private func montrer() {
        faute = true
        switch exercice.type {
        case .coup:
            bloque = true; marques = [:]; message = nil
            Task {
                let s = exercice.coups
                while rang < s.count {
                    fleche = s[rang]
                    try? await Task.sleep(for: .milliseconds(700))
                    fleche = nil
                    appliquer(s[rang]); rang += 1
                    try? await Task.sleep(for: .milliseconds(400))
                }
                fini = true; bloque = false
            }
        case .cases: marques = Dictionary(uniqueKeysWithValues: exercice.casesAttendues.map { ($0, .juste) }); fini = true
        case .qcm: fini = true
        case .jouer: defi?.arreter(); fini = true
        }
    }
}
