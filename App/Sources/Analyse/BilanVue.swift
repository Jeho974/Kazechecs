import Charts
import Coach
import Moteurs
import ReglesEchecs
import SwiftUI

extension QualiteCoup {
    var couleur: Color {
        switch self {
        case .theorie, .force: Palette.encreDouce
        case .brillant: Palette.lagon
        case .meilleur, .excellent, .bon: Palette.fougere
        case .imprecision: Palette.curcuma
        case .erreur: Color(clair: 0xB4530A, sombre: 0xF39A55)
        case .gaffe: Palette.letchi
        }
    }
    /// Annotation des échecs ; les symboles d'iOS n'existent pas pour « ?? » et « !! ».
    private var annotation: String? { switch self { case .brillant: "!!"; case .imprecision: "?!"; case .erreur: "?"; case .gaffe: "??"; default: nil } }
    @ViewBuilder var marque: some View {
        if let annotation { Text(verbatim: annotation).fontWeight(.heavy).fontDesign(.rounded) } else { Image(systemName: symbole) }
    }
    private var symbole: String {
        switch self {
        case .theorie: "book.closed"
        case .meilleur: "star.fill"
        case .excellent: "hand.thumbsup.fill"
        case .force: "arrow.right"
        default: "checkmark"
        }
    }
}

/// Bilan d'une partie : courbe, précision, moments clés et explication de chaque erreur.
struct BilanVue: View {
    let jouee: PartieJouee
    @Environment(Navigateur.self) private var nav
    @State private var indice = 0
    /// Variante jouée pas à pas : position de départ, coups et rang.
    @State private var variante: (depart: Position, coups: [Coup], rang: Int, titre: String)?
    @State private var effort = Bilans.Effort.normal
    @State private var rejouer: Rejeu?
    @State private var methode = false
    /// Réponse du coach montrée sur l'échiquier.
    @State private var coach: ReponseCoach?

    private struct Rejeu: Identifiable { var id: Int; var fen: String; var solution: Coup; var camp: Couleur; var joue: Coup }
    private var p: PartieJouee { Magasin.commun.parties.first { $0.id == jouee.id } ?? jouee }

    var body: some View {
        let g = p.partie, b = p.bilan, montre = coach.flatMap { c in faute(g, b).map { (c, $0) } }
        EcranEchiquier(espace: 8) {
            if let b { BarreEvaluation(evaluation: b.evaluations[min(indice, b.evaluations.count - 1)]).padding(.horizontal, 12) }
            Group {
                if let (c, a) = montre { EchiquierVue(position: c.position(a), orientation: p.camp ?? .blanc, dernierCoup: c.vue == .apres ? a.coup : nil, fleches: c.flechesVue, marques: c.marques) }
                else { EchiquierVue(position: position(g), orientation: p.camp ?? .blanc, dernierCoup: dernier(g), fleches: fleches(g, b), marques: marques(g, b)) }
            }.cadreEchiquier()
            if let v = variante { barreVariante(v) }
            else {
                RubanCoups(partie: g, indice: indice, teinte: { i in b.flatMap { i < $0.coups.count && ($0.coups[i].qualite.estFaute || $0.coups[i].qualite == .brillant) ? $0.coups[i].qualite.couleur : nil } }) { indice = $0 }
                Navigation(indice: $indice, total: g.coups.count)
            }
            ScrollView {
                VStack(spacing: 12) {
                    if let b {
                        if indice > 0, indice <= b.coups.count { detail(b.coups[indice - 1], g, b) }
                        courbe(b, g)
                        resume(b)
                        phases(b)
                        moments(b, g)
                        Button("Comment ce bilan est calculé") { methode = true }.font(.footnote)
                    } else { lancement }
                }
                .padding(.horizontal, 12).padding(.bottom, 20)
            }
        }
        .fondIle()
        .navigationTitle(p.titre).navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            Menu {
                Button("Analyser librement", systemImage: "arrow.triangle.branch") { nav.ouvrir(.pgn(ArbrePartie(p).pgn())) }
                ShareLink(item: ArbrePartie(p).pgn()) { Label("Partager le PGN", systemImage: "square.and.arrow.up") }
                Button(p.favori ? "Retirer des favoris" : "Ajouter aux favoris", systemImage: p.favori ? "star.slash" : "star") { var q = p; q.favori.toggle(); Magasin.commun.enregistrer(q) }
                if p.bilan != nil { Button("Refaire l'analyse", systemImage: "arrow.clockwise") { var q = p; q.bilan = nil; Magasin.commun.enregistrer(q) } }
            } label: { Label("Options", systemImage: "ellipsis.circle") }
        }
        .onAppear { if indice == 0, p.bilan == nil { indice = g.coups.count } }
        .onChange(of: indice) { coach = nil }
        .onChange(of: variante == nil) { coach = nil }
        .sheet(item: $rejouer) { r in RejouerMomentVue(fen: r.fen, camp: r.camp, solution: r.solution, joue: r.joue) }
        .sheet(isPresented: $methode) { MethodeVue() }
    }

    /// Faute affichée, relue pour le coach.
    private func faute(_ g: Partie, _ b: BilanEnregistre?) -> CoupAnalyse? {
        guard variante == nil, let b, indice > 0, indice <= b.coups.count, b.coups[indice - 1].qualite.estFaute else { return nil }
        let c = b.coups[indice - 1], l = c.lignes
        return CoupAnalyse(indice: c.indice, position: g.positions[c.indice], coup: g.coups[c.indice], avant: c.avant, apres: c.apres, meilleure: l.meilleure, refutation: l.refutation, perte: c.perte, qualite: c.qualite, phase: c.phase, humainJoue: c.humainJoue, humainMeilleur: c.humainMeilleur)
    }

    // MARK: Échiquier

    private func position(_ g: Partie) -> Position {
        if let v = variante { return v.coups.prefix(v.rang).reduce(v.depart) { $0.apres($1) } }
        return g.positions[min(indice, g.positions.count - 1)]
    }
    private func dernier(_ g: Partie) -> Coup? {
        if let v = variante { return v.rang > 0 ? v.coups[v.rang - 1] : nil }
        return indice > 0 && indice <= g.coups.count ? g.coups[indice - 1] : nil
    }
    private func fleches(_ g: Partie, _ b: BilanEnregistre?) -> [Fleche] {
        guard variante == nil, let b, indice > 0, indice <= b.coups.count else { return [] }
        let c = b.coups[indice - 1]
        guard c.qualite.estFaute, let m = c.lignes.refutation.first else { return [] }
        return [Fleche(m, .menace)]
    }
    private func marques(_ g: Partie, _ b: BilanEnregistre?) -> [Case: Marque] {
        guard variante == nil, let b, indice > 0, indice <= b.coups.count, b.coups[indice - 1].qualite.estFaute else { return [:] }
        return [g.coups[indice - 1].arrivee: .faux]
    }
    private func barreVariante(_ v: (depart: Position, coups: [Coup], rang: Int, titre: String)) -> some View {
        VStack(spacing: 4) {
            Text(verbatim: v.titre).font(.subheadline.bold())
            Text(verbatim: Notation.suite(v.coups, depuis: v.depart, style: Reglages.commun.notation)).font(.callout).multilineTextAlignment(.center)
            HStack {
                Button { variante!.rang -= 1 } label: { Image(systemName: "chevron.left").frame(maxWidth: .infinity, minHeight: 44) }.disabled(v.rang == 0).accessibilityLabel("Coup précédent")
                Button("Revenir à la partie") { variante = nil }
                Button { variante!.rang += 1 } label: { Image(systemName: "chevron.right").frame(maxWidth: .infinity, minHeight: 44) }.disabled(v.rang == v.coups.count).accessibilityLabel("Coup suivant")
            }
        }
        .padding(.horizontal, 12)
    }

    // MARK: Contenu

    @ViewBuilder private var lancement: some View {
        if let v = Bilans.commun.progression[p.id] {
            Carte {
                Text("Analyse en cours…").font(.headline)
                BarreProgression(valeur: v)
                Button("Arrêter") { Bilans.commun.annuler(p.id) }.buttonStyle(.secondaire)
            }
        } else {
            Carte {
                TitreSection("Bilan de la partie")
                Text("Stockfish évalue chaque coup, puis le coach explique tes erreurs.")
                Picker("Profondeur de l'analyse", selection: $effort) { ForEach(Bilans.Effort.allCases) { Text(verbatim: $0.nom).tag($0) } }.pickerStyle(.segmented)
                if let e = Bilans.commun.erreurs[p.id] { Bulle(texte: Text(verbatim: e), ton: .faux) }
                Button("Analyser") { Bilans.commun.lancer(p, effort: effort) }.buttonStyle(.principal).accessibilityIdentifier("analyser")
            }
        }
    }

    private func detail(_ c: BilanEnregistre.Coup, _ g: Partie, _ b: BilanEnregistre) -> some View {
        let pos = g.positions[c.indice], coup = g.coups[c.indice], l = c.lignes
        return Carte {
            HStack(spacing: 8) {
                c.qualite.marque.foregroundStyle(c.qualite.couleur).accessibilityHidden(true)
                Text(verbatim: noter(coup, dans: pos)).font(.title3.bold())
                Text(verbatim: c.qualite.nom).foregroundStyle(c.qualite.couleur).font(.headline)
                Spacer()
                if c.perte >= 1 { Text(verbatim: "−\(Int(c.perte.rounded())) %").font(.subheadline.monospacedDigit()).foregroundStyle(Palette.encreDouce).accessibilityLabel("\(Int(c.perte.rounded())) pour cent de chances perdues") }
            }
            if c.qualite.estFaute {
                HStack {
                    if !l.meilleure.isEmpty { Button("Meilleure suite") { variante = (pos, l.meilleure, 0, String(localized: "Ce qu'il fallait jouer")) }.buttonStyle(.secondaire) }
                    if !l.refutation.isEmpty { Button("Punition") { variante = (pos.apres(coup), l.refutation, 0, String(localized: "Ce que le coup permettait")) }.buttonStyle(.secondaire) }
                }
                if let m = l.meilleure.first {
                    Button("Rejoue ce moment") { rejouer = Rejeu(id: c.indice, fen: pos.fen, solution: m, camp: pos.trait, joue: coup) }.buttonStyle(.principal)
                }
                if let a = faute(g, b) {
                    let t = p.rythme.map { (reste: $0.restants[c.indice], depart: $0.depart) }
                    CoachVue(analyse: a, reconnues: DetecteurErreurs.reconnaitre(a, temps: t), choix: $coach)
                    if pos.trait == p.camp {
                        Button("En parler avec Mon Coach", systemImage: "bubble.left.and.text.bubble.right") {
                            let r = RouteAnalyse.coach(.init(fen: pos.fen, camp: p.camp, partie: p.id, indice: c.indice))
                            nav.onglet == .analyse ? nav.analyse.append(r) : nav.ouvrir(r)
                        }.buttonStyle(.secondaire).accessibilityIdentifier("parler-coach")
                    }
                }
                if let h = humain(c) { point("À ton niveau", h) }
            } else if let m = l.meilleure.first, m != coup {
                Text("Stockfish préférait \(noter(m, dans: pos)).").font(.subheadline).foregroundStyle(Palette.encreDouce)
            }
        }
    }
    private func point(_ t: LocalizedStringKey, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption.bold()).foregroundStyle(Palette.encreDouce)
            Text(verbatim: s).fixedSize(horizontal: false, vertical: true)
        }
    }
    /// Regard de Maia : erreur courante, coup difficile à trouver.
    private func humain(_ c: BilanEnregistre.Coup) -> String? {
        guard let j = c.humainJoue, let m = c.humainMeilleur else { return nil }
        let a = Int((j * 100).rounded()), b = Int((m * 100).rounded())
        if j >= 0.25 { return String(localized: "Erreur classique : environ \(a) % des joueurs de ce niveau jouent ce coup, \(b) % trouvent le meilleur.") }
        if m < 0.1 { return String(localized: "Le meilleur coup était difficile : seulement \(b) % des joueurs de ce niveau le trouvent.") }
        if m >= 0.4 { return String(localized: "Tu peux le trouver : \(b) % des joueurs de ce niveau jouent le meilleur coup.") }
        return String(localized: "À ce niveau, \(b) % des joueurs trouvent le meilleur coup et \(a) % jouent comme toi.")
    }

    private func courbe(_ b: BilanEnregistre, _ g: Partie) -> some View {
        Carte {
            TitreSection("Le fil de la partie")
            Chart {
                ForEach(Array(b.evaluations.enumerated()), id: \.offset) { i, e in
                    AreaMark(x: .value("Coup", i), yStart: .value("Égalité", 50), yEnd: .value("Chances des Blancs", e.probabiliteDeGain * 100)).foregroundStyle(Palette.lagon.opacity(0.22)).interpolationMethod(.monotone)
                    LineMark(x: .value("Coup", i), y: .value("Chances des Blancs", e.probabiliteDeGain * 100)).foregroundStyle(Palette.lagon).lineStyle(.init(lineWidth: 2)).interpolationMethod(.monotone)
                }
                RuleMark(y: .value("Égalité", 50)).foregroundStyle(Palette.encreDouce.opacity(0.5)).lineStyle(.init(lineWidth: 1))
                RuleMark(x: .value("Coup", indice)).foregroundStyle(Palette.letchi).lineStyle(.init(lineWidth: 1.5))
                ForEach(b.momentsCles(nil, max: 8)) { c in
                    PointMark(x: .value("Coup", c.indice + 1), y: .value("Chances des Blancs", b.evaluations[c.indice + 1].probabiliteDeGain * 100)).foregroundStyle(c.qualite.couleur).symbolSize(60)
                }
            }
            .chartYScale(domain: 0...100)
            .chartYAxis { AxisMarks(values: [0, 50, 100]) { v in AxisGridLine(); AxisValueLabel { if let n = v.as(Int.self) { Text(verbatim: "\(n) %") } } } }
            .chartXAxis { AxisMarks { v in AxisValueLabel { if let n = v.as(Int.self) { Text(verbatim: "\(n / 2 + 1)") } } } }
            .chartXScale(domain: 0...max(1, b.evaluations.count - 1))
            .frame(height: 150)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(.rect).gesture(DragGesture(minimumDistance: 0).onChanged { v in
                        guard let f = proxy.plotFrame, let x: Double = proxy.value(atX: v.location.x - geo[f].origin.x) else { return }
                        variante = nil
                        indice = min(max(0, Int(x.rounded())), g.coups.count)
                    })
                }
            }
            .accessibilityLabel("Chances de gain des Blancs au fil des coups")
            Text("Chances de gain des Blancs, en pour cent. Glisse le doigt pour parcourir la partie.").font(.caption).foregroundStyle(Palette.encreDouce)
        }
    }
    private func resume(_ b: BilanEnregistre) -> some View {
        Carte {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text("Précision").font(.headline)
                    ForEach(Couleur.allCases, id: \.self) { c in
                        VStack(alignment: .trailing) {
                            Text(verbatim: c == .blanc ? p.blancs : p.noirs).font(.caption).foregroundStyle(Palette.encreDouce).lineLimit(1)
                            Text(verbatim: b.precision(c).map { "\(Int($0.rounded())) %" } ?? "–").font(.title2.bold().monospacedDigit())
                        }.gridColumnAlignment(.trailing)
                    }
                }
                ForEach(QualiteCoup.allCases.filter { q in Couleur.allCases.contains { b.nombre(q, $0) > 0 } }, id: \.self) { q in
                    GridRow {
                        Label { Text(verbatim: q.nom) } icon: { q.marque.foregroundStyle(q.couleur) }.frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(Couleur.allCases, id: \.self) { Text(verbatim: "\(b.nombre(q, $0))").monospacedDigit() }
                    }.font(.subheadline)
                }
            }
        }
    }
    @ViewBuilder private func phases(_ b: BilanEnregistre) -> some View {
        let c = p.camp ?? .blanc
        Carte {
            Text(p.camp == nil ? "Perte moyenne par phase (Blancs)" : "Ta perte moyenne par phase").font(.headline)
            ForEach(PhaseJeu.allCases, id: \.self) { f in
                if let v = b.perteMoyenne(f, c) {
                    HStack {
                        Text(verbatim: f.nom)
                        Spacer()
                        Text(verbatim: String(format: "%.1f %%", locale: Locale(identifier: "fr"), v)).monospacedDigit().foregroundStyle(v < 2 ? Palette.fougere : v < 5 ? Palette.curcuma : Palette.letchi)
                    }.font(.subheadline)
                }
            }
            Text("Chances de gain perdues à chaque coup : moins, c'est mieux.").font(.caption).foregroundStyle(Palette.encreDouce)
        }
    }
    @ViewBuilder private func moments(_ b: BilanEnregistre, _ g: Partie) -> some View {
        let l = b.momentsCles(p.camp)
        Carte {
            TitreSection("Moments clés")
            if l.isEmpty { Text("Aucune erreur notable. Bravo !") }
            ForEach(l) { c in
                Button { variante = nil; indice = c.indice + 1 } label: {
                    HStack {
                        c.qualite.marque.foregroundStyle(c.qualite.couleur).frame(width: 24).accessibilityHidden(true)
                        Text(verbatim: "\(g.positions[c.indice].numeroCoup)\(g.positions[c.indice].trait == .blanc ? "." : "…") \(noter(g.coups[c.indice], dans: g.positions[c.indice]))").bold()
                        Text(verbatim: c.qualite.nom).foregroundStyle(c.qualite.couleur)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Palette.encreDouce).accessibilityHidden(true)
                    }
                    .frame(minHeight: 40).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

extension ArbrePartie {
    /// PGN complet d'une partie enregistrée, avec le bilan en commentaires.
    init(_ p: PartieJouee) {
        self.init(p.partie)
        entetes = ["Event": p.origine == .app ? "KazÉchecs" : p.categorie, "White": p.blancs, "Black": p.noirs, "Date": p.date.formatted(.verbatim("\(year: .defaultDigits).\(month: .twoDigits).\(day: .twoDigits)", timeZone: .current, calendar: .init(identifier: .gregorian)))]
        entetes[IdentitePartie.entete] = p.origine == .app ? p.id : nil
        if let a = IdentitePartie.adresse(p.id) { entetes["Site"] = a }
        if let e = p.eco { entetes["ECO"] = e }
        if let o = p.ouverture { entetes["Opening"] = o }
        resultat = p.resultat
        guard let b = p.bilan else { return }
        for c in b.coups where c.indice + 1 < noeuds.count {
            if let n = c.qualite.nag { annoter(c.indice + 1, [n]) }
            let t = [c.permet, c.aVoir].compactMap(\.self).joined(separator: " ")
            if !t.isEmpty { commenter(c.indice + 1, t) }
        }
    }
}

/// « Rejoue ce moment » : retrouver soi-même un bon coup dans la position critique.
struct RejouerMomentVue: View {
    var fen: String
    var camp: Couleur
    var solution: Coup
    var joue: Coup
    @Environment(\.dismiss) private var fermer
    @State private var position: Position = .initiale
    @State private var essai: Coup?
    @State private var verdict: (juste: Bool, texte: String)?
    @State private var verifie = false
    @State private var montre = false

    var body: some View {
        NavigationStack {
            EcranEchiquier(espace: 14) {
                EchiquierVue(position: position, orientation: camp, dernierCoup: essai, fleches: montre ? [Fleche(solution)] : [], camps: essai == nil && !verifie ? [camp] : [], surCoup: jouer).cadreEchiquier()
                VStack(spacing: 12) {
                    if let v = verdict { Bulle(texte: Text(verbatim: v.texte), ton: v.juste ? .juste : .faux) }
                    else if verifie { ProgressView("Stockfish vérifie…") }
                    else { Bulle(texte: Text("Trouve mieux que \(noter(joue, dans: depart)).")) }
                    if verdict != nil { Button("Réessayer") { remettre() }.buttonStyle(.secondaire) }
                    Button("Montrer la solution") { remettre(); montre = true }.buttonStyle(.secondaire).disabled(montre)
                }
                .padding(.horizontal, 12)
                Spacer()
            }
            .fondIle()
            .navigationTitle("Rejoue ce moment").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fermer") { fermer() } }
            .onAppear { position = depart }
        }
    }
    private var depart: Position { (try? Position(fen: fen)) ?? .initiale }
    private func remettre() { position = depart; essai = nil; verdict = nil; montre = false }
    private func jouer(_ c: Coup) {
        let p = depart
        Retours.commun.jouer(c, dans: p)
        essai = c; position = p.apres(c); montre = false
        if c == solution { conclure(true, String(localized: "\(noter(c, dans: p)), c'est le meilleur coup !")); return }
        if c == joue { conclure(false, String(localized: "C'est le coup de la partie. Cherche autre chose.")); return }
        verifie = true
        Task {
            var g = Partie(depart: p)
            let avant = try? await Regie.commune.evaluer(g, limite: .noeuds(300_000))
            g.jouer(c)
            let apres = g.finAutomatique == nil ? try? await Regie.commune.evaluer(g, limite: .noeuds(300_000)) : nil
            verifie = false
            if p.apres(c).estMat { conclure(true, String(localized: "Échec et mat !")); return }
            guard let a = avant?.premiere, let b = apres?.premiere else { conclure(false, String(localized: "Ce coup ne suffit pas.")); return }
            let perte = Classement.perte(avant: a.evaluation, apres: b.evaluation.inverse), s = noter(c, dans: p)
            if perte < Classement.bon { conclure(true, String(localized: "\(s) est un bon coup aussi.")) }
            else {
                let x = Explicateur.expliquer(CoupAnalyse(essai: c, dans: p, avant: a, apres: b, perte: perte))
                conclure(false, x.permet ?? String(localized: "\(s) laisse encore échapper \(Int(perte.rounded())) % de chances."))
            }
        }
    }
    private func conclure(_ j: Bool, _ t: String) { verdict = (j, t); Retours.commun.jouer(j ? .juste : .faux) }
}

struct MethodeVue: View {
    @Environment(\.dismiss) private var fermer
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TitreSection("Des pions aux chances de gain")
                    Text("Stockfish note chaque position en centièmes de pion. Cette note est convertie en chances de gain : 1 ÷ (1 + e^(−0,00368 × note)). Perdre un pion dans une position égale coûte donc cher, mais presque rien quand la partie est déjà gagnée.")
                    TitreSection("Qualité d'un coup")
                    Text("On compare les chances de gain avant et après le coup.")
                    ligne(.meilleur, "Le premier choix de Stockfish")
                    ligne(.excellent, "Moins de 2 % perdus")
                    ligne(.bon, "Moins de 5 %")
                    ligne(.imprecision, "De 5 à 10 %")
                    ligne(.erreur, "De 10 à 15 %")
                    ligne(.gaffe, "15 % ou plus")
                    ligne(.brillant, "Un vrai sacrifice, seul bon coup de la position")
                    ligne(.theorie, "Position connue de la base d'ouvertures")
                    ligne(.force, "Un seul coup légal")
                    TitreSection("Précision")
                    Text("Chaque coup reçoit un score selon les chances perdues, avec la formule publiée par Lichess. La précision combine une moyenne pondérée par l'agitation de la partie et une moyenne harmonique, qui pénalise les gaffes.")
                    TitreSection("Explications")
                    Text("Des détecteurs repèrent les motifs (fourchette, clouage, pièce en prise…), puis Stockfish confirme leur gain. Si rien n'est certain, l'app montre seulement la suite et l'évaluation.")
                    TitreSection("Regard humain")
                    Text("Maia-3 estime la part de joueurs d'un niveau donné qui jouent chaque coup. Ces pourcentages sont des estimations, pas des statistiques exactes.")
                }
                .padding(16)
            }
            .fondIle().navigationTitle("Méthode").navigationBarTitleDisplayMode(.inline).toolbar { Button("Fermer") { fermer() } }
        }
    }
    private func ligne(_ q: QualiteCoup, _ t: LocalizedStringKey) -> some View {
        HStack {
            q.marque.foregroundStyle(q.couleur).frame(width: 26).accessibilityHidden(true)
            Text(verbatim: q.nom).bold()
            Spacer()
            Text(t).font(.subheadline).foregroundStyle(Palette.encreDouce).multilineTextAlignment(.trailing)
        }
    }
}
