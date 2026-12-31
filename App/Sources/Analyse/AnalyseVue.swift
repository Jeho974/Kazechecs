import Contenus
import Moteurs
import ReglesEchecs
import SwiftUI
import UniformTypeIdentifiers

/// Onglet « Analyse » : échiquier libre, import, bibliothèque.
struct AnalyseVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        @Bindable var nav = nav
        NavigationStack(path: $nav.analyse) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Carte {
                        acces("bubble.left.and.text.bubble.right", "Mon Coach", "Pose tes questions sur une position", .coach(.init()), "mon-coach")
                        Divider()
                        acces("arrow.triangle.branch", "Échiquier d'analyse", "Explore librement, avec Stockfish", .libre(nil), "analyse-libre")
                        Divider()
                        acces("square.grid.3x3.square", "Composer une position", "Pour l'analyser", .editeur)
                        Divider()
                        acces("square.and.arrow.down", "Importer", "Fichier ou texte PGN, FEN, parties en ligne", .importer)
                    }
                    let l = Magasin.commun.parties
                    HStack {
                        TitreSection("Mes parties")
                        Spacer()
                        if l.count > 5 { Button("Tout voir (\(l.count))") { nav.analyse.append(.bibliotheque) } }
                    }
                    if l.isEmpty {
                        Carte {
                            Text("Tes parties terminées apparaîtront ici, prêtes à être analysées.").foregroundStyle(Palette.encreDouce)
                            Button("Jouer une partie") { nav.onglet = .jouer }.buttonStyle(.secondaire)
                        }
                    }
                    ForEach(l.prefix(5)) { LignePartie(p: $0) }
                }
                .padding(16)
            }
            .fondIle()
            .navigationTitle("Analyse")
            .navigationDestination(for: RouteAnalyse.self) { r in
                switch r {
                case .bilan(let id):
                    if let p = Magasin.commun.parties.first(where: { $0.id == id }) { BilanVue(jouee: p) } else { ContentUnavailableView("Partie introuvable", systemImage: "questionmark.folder") }
                case .libre(let fen): AnalyseLibreVue(arbre: ArbrePartie(depart: fen.flatMap { try? Position(fen: $0) } ?? .initiale))
                case .pgn(let t): AnalyseLibreVue(arbre: (try? LecteurPGN.lire(t)) ?? ArbrePartie())
                case .editeur: EditeurVue(titreAction: "Analyser cette position") { nav.analyse.append(.libre($0.fen)) }
                case .importer: ImportVue()
                case .bibliotheque: BibliothequeVue()
                case .coach(let c): MonCoachVue(c)
                }
            }
        }
    }
    private func acces(_ s: String, _ t: LocalizedStringKey, _ d: LocalizedStringKey, _ r: RouteAnalyse, _ id: String = "") -> some View {
        Button { nav.analyse.append(r) } label: { LigneAcces(symbole: s, titre: Text(t), detail: Text(d)) }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}

struct LignePartie: View {
    var p: PartieJouee
    @Environment(Navigateur.self) private var nav
    var body: some View {
        Button { nav.onglet == .analyse ? nav.analyse.append(.bilan(p.id)) : nav.ouvrir(.bilan(p.id)) } label: {
            HStack(spacing: 12) {
                MiniEchiquier(position: p.partie.position, orientation: p.camp ?? .blanc).frame(width: 62)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(verbatim: p.titre).font(.headline).foregroundStyle(Palette.encre).lineLimit(1)
                        if p.favori { Image(systemName: "star.fill").foregroundStyle(Palette.curcuma).imageScale(.small).accessibilityLabel("Favori") }
                    }
                    Text(verbatim: p.ouverture ?? p.cadence).font(.footnote).foregroundStyle(Palette.encreDouce).lineLimit(1)
                    HStack(spacing: 6) {
                        Pastille(texte: resultat, couleur: p.score == 1 ? Palette.fougere : p.score == 0 ? Palette.letchi : Palette.encreDouce)
                        Text(p.date, format: .dateTime.day().month().year()).font(.caption).foregroundStyle(Palette.encreDouce)
                        if let c = p.camp, let v = p.bilan?.precision(c) { Text(verbatim: "\(Int(v.rounded())) %").font(.caption.bold()).foregroundStyle(Palette.lagon).accessibilityLabel("Précision \(Int(v.rounded())) pour cent") }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10).background(Palette.carte, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.trait) }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(p.favori ? "Retirer des favoris" : "Ajouter aux favoris", systemImage: "star") { var q = p; q.favori.toggle(); Magasin.commun.enregistrer(q) }
            ShareLink(item: ArbrePartie(p).pgn()) { Label("Partager le PGN", systemImage: "square.and.arrow.up") }
            Button("Supprimer", systemImage: "trash", role: .destructive) { Magasin.commun.supprimer(p) }
        }
    }
    private var resultat: LocalizedStringKey {
        switch p.score {
        case 1: "Gagnée"
        case 0: "Perdue"
        case .some: "Nulle"
        case nil: "\(p.resultat == .nulle ? "½–½" : p.resultat.rawValue)"
        }
    }
}

struct BibliothequeVue: View {
    private enum Filtre: Hashable, CaseIterable { case toutes, favoris, gagnees, perdues, importees }
    @State private var recherche = ""
    @State private var filtre = Filtre.toutes
    var body: some View {
        let l = Magasin.commun.parties.filter(garder)
        ScrollView {
            LazyVStack(spacing: 10) {
                Picker("Filtre", selection: $filtre) {
                    Text("Toutes").tag(Filtre.toutes); Text("Favoris").tag(Filtre.favoris); Text("Gagnées").tag(Filtre.gagnees); Text("Perdues").tag(Filtre.perdues); Text("Importées").tag(Filtre.importees)
                }.pickerStyle(.segmented)
                if l.isEmpty { ContentUnavailableView("Aucune partie", systemImage: "magnifyingglass", description: Text("Change le filtre ou la recherche.")) }
                ForEach(l) { LignePartie(p: $0) }
                if !l.isEmpty { ShareLink(item: l.map { ArbrePartie($0).pgn() }.joined(separator: "\n")) { Label("Exporter ces parties (PGN)", systemImage: "square.and.arrow.up") }.padding() }
            }
            .padding(12)
        }
        .fondIle()
        .searchable(text: $recherche, prompt: "Joueur, ouverture, code ECO")
        .navigationTitle("Mes parties").navigationBarTitleDisplayMode(.inline)
    }
    private func garder(_ p: PartieJouee) -> Bool {
        switch filtre {
        case .toutes: break
        case .favoris: if !p.favori { return false }
        case .gagnees: if p.score != 1 { return false }
        case .perdues: if p.score != 0 { return false }
        case .importees: if p.origine == .app { return false }
        }
        guard !recherche.isEmpty else { return true }
        return [p.blancs, p.noirs, p.ouverture ?? "", p.eco ?? "", p.categorie].contains { $0.localizedStandardContains(recherche) }
    }
}

/// Analyse libre : arbre de variantes, flèches, moteur en direct.
struct AnalyseLibreVue: View {
    @State var arbre: ArbrePartie
    @State private var noeud = 0
    @State private var direct = AnalyseDirecte()
    @State private var moteurActif = true
    @State private var orientation = Couleur.blanc
    @State private var fleches: [Int: [Fleche]] = [:]
    @State private var traceur: Case??
    @State private var ouverture: NomOuverture?
    @State private var commentaire: String?
    @State private var enregistree = false
    @Environment(Navigateur.self) private var nav

    private var flechesAffichees: [Fleche] {
        var l = fleches[noeud] ?? []
        if moteurActif, traceur == nil, let c = direct.lignes.first?.coups.first, direct.position == arbre[noeud].position { l.insert(Fleche(c), at: 0) }
        return l
    }
    private var marques: [Case: Marque] {
        if case .some(.some(let c)) = traceur { return [c: .attention] }
        return [:]
    }
    @ViewBuilder private func echiquier(_ p: Position) -> some View {
        if traceur == nil {
            EchiquierVue(position: p, orientation: orientation, dernierCoup: arbre[noeud].coup, fleches: flechesAffichees, camps: [.blanc, .noir], surCoup: { jouer($0) })
        } else {
            EchiquierVue(position: p, orientation: orientation, dernierCoup: arbre[noeud].coup, fleches: flechesAffichees, marques: marques, surCase: { tracer($0) })
        }
    }

    var body: some View {
        let p = arbre[noeud].position
        EcranEchiquier(espace: 8) {
            if moteurActif { BarreEvaluation(evaluation: direct.evaluation).padding(.horizontal, 12) }
            echiquier(p).cadreEchiquier()
            barre
            ScrollView { details(p) }
        }
        .fondIle()
        .navigationTitle("Analyse libre").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar { menu }
        .onAppear { analyser() }
        .onDisappear { direct.arreter() }
        .onChange(of: noeud) { analyser() }
        .onChange(of: moteurActif) { analyser() }
        .alert("Commentaire", isPresented: .init(get: { commentaire != nil }, set: { if !$0 { commentaire = nil } })) {
            TextField("Ton commentaire", text: .init(get: { commentaire ?? "" }, set: { commentaire = $0 }))
            Button("Enregistrer") { if let c = commentaire { arbre.commenter(noeud, c) }; commentaire = nil }
            Button("Annuler", role: .cancel) { commentaire = nil }
        }
        .alert("Partie ajoutée", isPresented: $enregistree) { Button("OK") {} } message: { Text("Tu la retrouveras dans « Mes parties ».") }
    }

    private func details(_ p: Position) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if traceur != nil { Text("Touche la case de départ puis celle d'arrivée. La même flèche deux fois l'efface.").font(.footnote).foregroundStyle(Palette.encreDouce) }
            if let o = ouverture { Text(verbatim: "\(o.eco) · \(o.nom)").font(.subheadline).foregroundStyle(Palette.encreDouce) }
            if moteurActif { lignes(p) }
            ArbreVue(arbre: arbre, noeud: $noeud)
            if !arbre[noeud].commentaire.isEmpty { Bulle(texte: Text(verbatim: arbre[noeud].commentaire)) }
            if noeud != 0 {
                HStack {
                    Button("Commenter") { commentaire = arbre[noeud].commentaire }.buttonStyle(.secondaire)
                    Menu {
                        Button("Faire de cette ligne la principale", systemImage: "arrow.up") { arbre.promouvoir(noeud) }
                        Button("Supprimer à partir d'ici", systemImage: "trash", role: .destructive) { let n = noeud; noeud = arbre[n].parent ?? 0; arbre.supprimer(n) }
                    } label: { Text("Variante").font(.headline).frame(maxWidth: .infinity, minHeight: 48).background(Palette.lagon.opacity(0.1), in: .rect(cornerRadius: 14)) }
                }
            }
        }
        .padding(.horizontal, 12).padding(.bottom, 16)
    }

    private var menu: some View {
        Menu {
            Toggle("Stockfish", systemImage: "cpu", isOn: $moteurActif)
            Picker("Nombre de lignes", selection: $direct.nombreDeLignes) { ForEach(1...5, id: \.self) { Text("\($0) lignes").tag($0) } }
            Button("Demander à Mon Coach", systemImage: "bubble.left.and.text.bubble.right") { nav.analyse.append(.coach(.init(fen: arbre[noeud].position.fen, camp: orientation))) }
            Button("Retourner l'échiquier", systemImage: "arrow.up.arrow.down") { orientation = orientation.adverse }
            Button("Copier la FEN", systemImage: "doc.on.doc") { UIPasteboard.general.string = arbre[noeud].position.fen }
            Button("Copier le PGN", systemImage: "doc.on.clipboard") { UIPasteboard.general.string = arbre.pgn() }
            ShareLink(item: arbre.pgn()) { Label("Partager le PGN", systemImage: "square.and.arrow.up") }
            Button("Ajouter à mes parties", systemImage: "tray.and.arrow.down") { ajouterAMesParties() }.disabled(arbre.lignePrincipale.isEmpty)
        } label: { Label("Options", systemImage: "ellipsis.circle") }
    }

    /// Une partie de la bibliothèque retravaillée ici est ajoutée à part : l'originale et son bilan restent.
    private func ajouterAMesParties() {
        var p = PartieJouee(arbre: arbre)
        if Magasin.commun.parties.contains(where: { $0.id == p.id }) { p.id = UUID().uuidString; p.identite?.officiel = nil }
        Magasin.commun.enregistrer(p)
        enregistree = true
    }

    private var barre: some View {
        HStack(spacing: 0) {
            bouton("backward.end.fill", "Début", .upArrow, noeud != 0) { noeud = 0 }
            bouton("chevron.left", "Coup précédent", .leftArrow, noeud != 0) { noeud = arbre[noeud].parent ?? 0 }
            bouton("chevron.right", "Coup suivant", .rightArrow, arbre.suivant(noeud) != nil) { noeud = arbre.suivant(noeud) ?? noeud }
            bouton("forward.end.fill", "Fin", .downArrow, arbre.suivant(noeud) != nil) { noeud = arbre.ligne(depuis: noeud).last ?? noeud }
            bouton(traceur == nil ? "pencil.tip" : "pencil.tip.crop.circle.fill", traceur == nil ? "Tracer des flèches" : "Arrêter de tracer", "t", true) { traceur = traceur == nil ? .some(nil) : nil }
        }
    }
    private func bouton(_ s: String, _ l: LocalizedStringKey, _ touche: KeyEquivalent, _ actif: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: s).font(.title3).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.keyboardShortcut(touche, modifiers: []).disabled(!actif).accessibilityLabel(l)
    }

    @ViewBuilder private func lignes(_ p: Position) -> some View {
        Carte(espacement: 8) {
            if let e = direct.erreur { Bulle(texte: Text(verbatim: e), ton: .faux) }
            else if p.estMat { Text("Échec et mat.").font(.headline) }
            else if p.estPat { Text("Pat : partie nulle.").font(.headline) }
            else {
                HStack {
                    Text("Stockfish 19").font(.caption.bold())
                    Spacer()
                    Text("Profondeur \(direct.profondeur) · \(direct.vitesse / 1000) k nœuds/s").font(.caption.monospacedDigit())
                }.foregroundStyle(Palette.encreDouce)
                if direct.lignes.isEmpty { ProgressView().frame(maxWidth: .infinity) }
                // Les lignes reçues concernent toujours la position analysée, jamais la suivante.
                if direct.position == p {
                    ForEach(direct.lignes, id: \.rang) { l in
                        Button { if let c = l.coups.first { jouer(c) } } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(verbatim: l.evaluation.pourBlancs(trait: p.trait).texte).font(.subheadline.bold().monospacedDigit()).frame(width: 56, alignment: .leading)
                                Text(verbatim: Notation.suite(l.coups, depuis: p, style: Reglages.commun.notation, max: 10)).font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }.contentShape(.rect)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
    private func jouer(_ c: Coup) {
        let p = arbre[noeud].position
        guard let n = arbre.ajouter(c, apres: noeud) else { return }
        Retours.commun.jouer(c, dans: p)
        noeud = n
    }
    private func tracer(_ c: Case) {
        guard let t = traceur else { return }
        guard let d = t else { traceur = .some(c); return }
        if d != c {
            let f = Fleche(d, c, .personnelle)
            if let i = fleches[noeud]?.firstIndex(of: f) { fleches[noeud]!.remove(at: i) } else { fleches[noeud, default: []].append(f) }
        }
        traceur = .some(nil)
    }
    private func analyser() {
        var g = Partie(depart: arbre.racine.position)
        for n in arbre.chemin(jusqua: noeud).dropFirst() { g.jouer(arbre[n].coup!) }
        if moteurActif { direct.analyser(g) } else { direct.arreter() }
        Task { let r = try? await Bases.ouvertures?.reconnaitre(g); if arbre[noeud].position == g.position { ouverture = r?.ouverture } }
    }
}

nonisolated extension PartieJouee {
    /// Partie importée ou construite dans l'analyse libre.
    init(arbre a: ArbrePartie, origine: Origine = .pgn, camp: Couleur? = nil) {
        func e(_ k: String) -> String? { a.entetes[k].flatMap { $0.isEmpty || $0 == "?" ? nil : $0 } }
        let g = a.partie
        var c = e("TimeControl") ?? ""
        let t = c.split(separator: "+").compactMap { Int($0) }
        let cadence = t.first.map { Cadence(secondes: $0, increment: t.count > 1 ? t[1] : 0) }
        c = cadence?.texte ?? String(localized: "Importée")
        self.init(blancs: e("White") ?? Couleur.blanc.nom, noirs: e("Black") ?? Couleur.noir.nom, camp: camp, niveauAdverse: camp.flatMap { e($0 == .blanc ? "BlackElo" : "WhiteElo") }.flatMap { Int($0) },
                  fen: g.depart == .initiale ? nil : g.depart.fen, coups: g.coups.map(\.uci).joined(separator: " "), resultat: a.resultat, cadence: c,
                  categorie: (cadence?.categorie ?? .sansLimite).rawValue, eco: e("ECO"), origine: origine)
        let d = (e("UTCDate") ?? e("Date"))?.split(separator: ".").compactMap { Int($0) } ?? []
        if d.count == 3, let x = Calendar(identifier: .gregorian).date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: 12)) { date = x }
        // L'heure exacte, quand elle est donnée en temps universel, classe les parties d'une même journée.
        let h = e("UTCTime")?.split(separator: ":").compactMap { Int($0) } ?? []
        if e("UTCDate") != nil, d.count == 3, h.count == 3 {
            var utc = Calendar(identifier: .gregorian)
            utc.timeZone = .gmt
            if let x = utc.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: h[0], minute: h[1], second: h[2])) { date = x }
        }
        identite = identite(a.entetes, jour: d.count == 3 ? Date.jourISO(d[0], d[1], d[2]) : "")
        if let o = identite?.officiel { id = o }
    }
    func identite(_ entetes: [String: String], jour: String) -> IdentitePartie {
        IdentitePartie(entetes: entetes, blancs: blancs, noirs: noirs, coups: coups, fen: fen, jour: jour)
    }
}

/// Arbre de coups : ligne principale en gras, variantes en retrait.
struct ArbreVue: View {
    var arbre: ArbrePartie
    @Binding var noeud: Int

    private struct Segment: Identifiable { var id: Int; var niveau: Int; var noeuds: [Int] }

    var body: some View {
        let l = segments()
        if !l.isEmpty {
            Carte(espacement: 6) {
                ForEach(l) { s in
                    Enroulement(espace: 2) {
                        ForEach(s.noeuds, id: \.self) { n in
                            let p = arbre[arbre[n].parent!].position
                            Button { noeud = n } label: {
                                Text(verbatim: (p.trait == .blanc ? "\(p.numeroCoup). " : n == s.noeuds.first ? "\(p.numeroCoup)… " : "") + noter(arbre[n].coup!, dans: p) + nag(arbre[n].nags))
                                    .font(s.niveau == 0 ? .callout.weight(.semibold) : .footnote)
                                    .padding(.horizontal, 6).padding(.vertical, 6)
                                    .background(noeud == n ? Palette.lagon.opacity(0.2) : .clear, in: .rect(cornerRadius: 6))
                            }
                            .buttonStyle(.plain).foregroundStyle(s.niveau == 0 ? Palette.encre : Palette.encreDouce)
                            .accessibilityLabel(Text(verbatim: Notation.vocal(arbre[n].coup!, dans: p)))
                        }
                    }
                    .padding(.leading, CGFloat(min(s.niveau, 5)) * 14)
                }
            }
        }
    }
    private func nag(_ l: [Int]) -> String { l.compactMap { [1: "!", 2: "?", 3: "!!", 4: "??", 5: "!?", 6: "?!"][$0] }.joined() }
    /// Découpe l'arbre en morceaux de ligne, interrompus par les variantes.
    private func segments() -> [Segment] {
        var r: [Segment] = [], k = 0
        func parcourir(_ depart: Int, _ premier: Int, _ niveau: Int) {
            var s: [Int] = [premier], parent = depart, n = premier
            func vider() { if !s.isEmpty { r.append(Segment(id: k, niveau: niveau, noeuds: s)); k += 1; s = [] } }
            while true {
                if arbre[parent].enfants.first == n, arbre[parent].enfants.count > 1 {
                    vider()
                    for v in arbre[parent].enfants.dropFirst() { parcourir(parent, v, niveau + 1) }
                }
                guard let e = arbre[n].enfants.first else { break }
                parent = n; n = e; s.append(e)
            }
            vider()
        }
        if let p = arbre.racine.enfants.first { parcourir(0, p, 0) }
        return r
    }
}

/// Disposition en lignes, avec retour automatique.
nonisolated struct Enroulement: Layout {
    var espace: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let l = proposal.width ?? .infinity, r = ranger(l, subviews)
        return CGSize(width: l.isFinite ? l : r.largeur, height: r.hauteur)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, ranger(b.width, subviews).lieux) { v.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) }
    }
    private func ranger(_ l: CGFloat, _ s: Subviews) -> (lieux: [CGPoint], largeur: CGFloat, hauteur: CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0, m: CGFloat = 0, r: [CGPoint] = []
        for v in s {
            let t = v.sizeThatFits(.unspecified)
            if x > 0, x + t.width > l { x = 0; y += h + espace; h = 0 }
            r.append(CGPoint(x: x, y: y))
            x += t.width + espace; m = max(m, x); h = max(h, t.height)
        }
        return (r, m, y + h)
    }
}
