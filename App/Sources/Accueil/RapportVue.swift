import Coach
import Contenus
import Progression
import ReglesEchecs
import SwiftUI

extension RapportHebdo.Objectif {
    var texte: String {
        switch self {
        case .regularite(let n): String(localized: "T'entraîner \(n) jours, même dix minutes.")
        case .corriger(let f): String(localized: "Corriger une habitude : \(f.nom.lowercased()).")
        case .fautes(let n): String(localized: "Rester à \(Int(n)) erreurs ou moins par partie.")
        case .progresser(let c): String(localized: "Progresser en \(c.nom.lowercased()).")
        case .analyser: String(localized: "Jouer une partie longue, puis lire son bilan.")
        }
    }
}

/// Rapport d'une semaine, prêt à être affiché ou exporté. Aucun calcul n'a lieu hors de l'iPhone.
struct Rapport {
    var r: RapportHebdo
    var meilleure: PartieJouee?
    var erreur: FauteJoueur?
    var finale: Finale?
    /// Séances conseillées pour les jours suivants.
    var programme: [(jour: Date, etapes: [EtapeSeance])] = []
    var enCours: Bool

    static func composer(decalage: Int) async -> Rapport {
        let m = Magasin.commun, s = SuiviJoueur.commun
        await s.actualiser()
        let semaine = RapportHebdo.semaine(.now, decalage: decalage), parties = await Comptes.parties(m.parties)
        let r = RapportHebdo(semaine: semaine, parties: parties, jours: m.jours.values.map { JourCompte(date: $0.date, minutes: $0.minutes, puzzles: $0.puzzles, lecons: $0.lecons, parties: $0.parties) },
                             puzzles: m.puzzles.map { ($0.date, $0.reussi, $0.classementApres) }, competences: s.competences, habitudes: s.habitudes)
        var x = Rapport(r: r, enCours: decalage == 0)
        x.meilleure = r.meilleure.flatMap { b in m.parties.first { $0.id == b.id } }
        // La plus instructive : une habitude d'abord, sinon la plus coûteuse dont la cause est reconnue.
        let habitudes = Set(s.habitudes.filter(\.estRecurrente).map(\.faiblesse))
        func poids(_ f: FauteJoueur) -> (Int, Double, String) { (f.reconnues.contains { habitudes.contains($0.faiblesse) } ? 1 : 0, f.analyse?.perte ?? 0, f.id) }
        x.erreur = s.fautes.values.filter { semaine.contains($0.date) && !$0.reconnues.isEmpty && $0.analyse != nil }.max { poids($0) < poids($1) }
        var e = EtatJoueur.actuel
        x.finale = e.finale.flatMap { f in Contenus.finales.first { $0.id == f } }
        // Les révisions futures ne sont pas connues d'avance : le programme montre seulement le travail de fond.
        e.erreursDues = 0; e.puzzlesDus = 0; e.ouverturesDues = 0; e.leconsDues = []
        let c = Calendar.current, depart = decalage == 0 ? c.date(byAdding: .day, value: 1, to: semaine.upperBound) ?? .now : .now, brut = Profil.commun.d.dureeSeance
        let duree = Planificateur.durees.min { abs($0 - brut) < abs($1 - brut) } ?? 20
        for i in [0, 2, 4] {
            guard let j = c.date(byAdding: .day, value: i, to: depart) else { continue }
            e.jour = j.numeroDeJour
            x.programme.append((j, Planificateur.composer(minutes: duree, etat: e)))
        }
        return x
    }
    var dates: String {
        // Le dernier jour, à minuit moins une milliseconde.
        "\(r.semaine.lowerBound.formatted(.dateTime.day().month(.wide))) – \(r.semaine.upperBound.formatted(.dateTime.day().month(.wide).year()))"
    }
}

/// Chaque partie du rapport est une vue séparée : l'écran les empile, le PDF les répartit sur des pages.
struct SectionsRapport {
    var x: Rapport
    var ouvrir: ((RouteAnalyse) -> Void)?

    var toutes: [AnyView] {
        var l = [AnyView(temps), AnyView(parties), AnyView(competences)]
        if let m = x.meilleure { l.append(AnyView(meilleure(m))) }
        if let e = x.erreur { l.append(AnyView(erreur(e))) }
        l += [AnyView(aTravailler), AnyView(suite)]
        return l
    }
    private func ligne(_ t: LocalizedStringKey, _ v: String) -> some View {
        HStack(alignment: .firstTextBaseline) { Text(t).foregroundStyle(Palette.encre); Spacer(minLength: 12); Text(verbatim: v).fontWeight(.semibold).monospacedDigit().foregroundStyle(Palette.encre) }.accessibilityElement(children: .combine)
    }
    private var temps: some View {
        let r = x.r
        return Carte {
            TitreSection("Ta semaine")
            ligne("Temps d'entraînement", StatistiquesVue.duree(r.minutes))
            ligne("Jours actifs", "\(r.joursActifs) / 7")
            ligne("Puzzles réussis", r.puzzles == 0 ? "0" : "\(r.puzzlesReussis) / \(r.puzzles)")
            ligne("Leçons", "\(r.lecons)")
            if let c = r.classement { let e = Int((c.apres - c.avant).rounded()); ligne("Niveau en puzzles", "\(Int(c.apres.rounded())) (\(e >= 0 ? "+" : "−")\(abs(e)))") }
        }
    }
    private var parties: some View {
        let s = x.r.statistiques, v = x.r.precedentes
        return Carte {
            TitreSection("Tes parties")
            if s.total.parties == 0 { Text("Aucune partie terminée cette semaine.").foregroundStyle(Palette.encreDouce) }
            else {
                BarreResultats(r: s.total)
                if let p = s.total.precision {
                    ligne("Précision", "\(Int(p.rounded())) %")
                    if let a = v.total.precision { ligne("Semaine d'avant", "\(Int(a.rounded())) %") }
                }
                if let e = s.erreursParPartie { ligne("Erreurs et gaffes par partie", StatistiquesVue.decimal(e)) }
                if s.analysees.count < s.parties.count { Text("\(s.analysees.count) parties analysées sur \(s.parties.count).").font(.caption).foregroundStyle(Palette.encreDouce) }
            }
        }
    }
    private var competences: some View {
        Carte {
            TitreSection("Points forts et points faibles")
            if x.r.forts.isEmpty && x.r.faibles.isEmpty { Text("Pas encore assez de données. Analyse au moins trois parties.").foregroundStyle(Palette.encreDouce) }
            ForEach(x.r.forts) { c in Label { Text(verbatim: c.nom).foregroundStyle(Palette.encre) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.fougere) } }
            ForEach(x.r.faibles) { c in Label { Text(verbatim: c.nom).foregroundStyle(Palette.encre) } icon: { Image(systemName: "scope").foregroundStyle(Palette.letchi) } }
            Text("D'après toutes tes parties et tes puzzles.").font(.caption).foregroundStyle(Palette.encreDouce)
        }
    }
    private func meilleure(_ p: PartieJouee) -> some View {
        Carte {
            TitreSection("Ta meilleure partie")
            Text(verbatim: p.titre).font(.headline).foregroundStyle(Palette.encre)
            if let c = p.camp, let b = p.bilan?.precision(c) { Text("\(Int(b.rounded())) % de précision en \(p.nombreDeCoups) coups").font(.subheadline).foregroundStyle(Palette.encreDouce) }
            if let ouvrir { Button("Revoir la partie") { ouvrir(.bilan(p.id)) }.buttonStyle(.secondaire) }
        }
    }
    private func erreur(_ f: FauteJoueur) -> some View {
        Carte {
            TitreSection("L'erreur la plus instructive")
            HStack(alignment: .top, spacing: 14) {
                MiniEchiquier(position: f.position, orientation: f.position.trait).frame(width: 130, height: 130)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(f.reconnues, id: \.self) { Text(verbatim: $0.faiblesse.nom).font(.headline).foregroundStyle(Palette.encre) }
                    if let j = f.joue { Text("Tu as joué \(noter(j, dans: f.position)).").font(.subheadline).foregroundStyle(Palette.encre) }
                    if let m = f.solution.first { Text("Meilleur coup : \(noter(m, dans: f.position)).").font(.subheadline).foregroundStyle(Palette.encre) }
                    Text(verbatim: f.titre).font(.caption).foregroundStyle(Palette.encreDouce)
                }
            }
        }
    }
    private var aTravailler: some View {
        Carte {
            TitreSection("À travailler")
            if let o = x.r.ouverture { ligne("Ouverture", o.nom); Text("\(Int((o.taux * 100).rounded())) % des points en \(o.parties) parties.").font(.caption).foregroundStyle(Palette.encreDouce) }
            else { Text("Aucune ouverture ne se détache : il faut au moins deux parties avec la même.").font(.subheadline).foregroundStyle(Palette.encreDouce) }
            if let f = x.finale { ligne("Finale", f.nom) }
        }
    }
    private var suite: some View {
        Carte {
            TitreSection("Objectif de la semaine suivante")
            Text(verbatim: x.r.objectif.texte).font(.headline).foregroundStyle(Palette.lagon)
            Divider()
            Text("Programme conseillé").font(.headline).foregroundStyle(Palette.encre)
            ForEach(x.programme, id: \.jour) { j in
                VStack(alignment: .leading, spacing: 3) {
                    let d = j.jour.formatted(.dateTime.weekday(.wide).day().month().locale(Locale(identifier: "fr")))
                    Text(verbatim: d.prefix(1).uppercased() + d.dropFirst()).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.encre)
                    ForEach(j.etapes) { e in Label { Text(verbatim: e.titre).foregroundStyle(Palette.encre) } icon: { Image(systemName: e.symbole).foregroundStyle(Palette.lagon) }.font(.subheadline) }
                }
            }
            Text("Tes révisions du jour s'y ajoutent.").font(.caption).foregroundStyle(Palette.encreDouce)
        }
    }
}

struct RapportVue: View {
    @State var decalage: Int
    var ouvrir: (RouteAnalyse) -> Void
    @State private var x: Rapport?
    @State private var pdf: URL?
    @State private var echec = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Button { decalage -= 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.accessibilityLabel("Semaine précédente")
                    Spacer()
                    if let x { VStack { Text(verbatim: x.dates).font(.headline).multilineTextAlignment(.center); if x.enCours { Text("Semaine en cours").font(.caption).foregroundStyle(Palette.encreDouce) } } }
                    Spacer()
                    Button { decalage += 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }.accessibilityLabel("Semaine suivante").disabled(decalage >= 0)
                }
                if let x {
                    if x.r.estVide { Carte { Text("Rien d'enregistré cette semaine-là.").foregroundStyle(Palette.encreDouce) } }
                    else {
                        let l = SectionsRapport(x: x, ouvrir: ouvrir).toutes
                        ForEach(l.indices, id: \.self) { l[$0] }
                        if let pdf { ShareLink(item: pdf) { Label("Partager le PDF", systemImage: "square.and.arrow.up") }.buttonStyle(.principal).accessibilityIdentifier("partager-pdf") }
                        else { Button("Créer le PDF") { pdf = PDFRapport.ecrire(x); echec = pdf == nil }.buttonStyle(.principal).accessibilityIdentifier("creer-pdf") }
                    }
                } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
            }.padding(16)
        }
        .fondIle().navigationTitle("Rapport de la semaine").navigationBarTitleDisplayMode(.inline)
        .task(id: decalage) { pdf = nil; let r = await Rapport.composer(decalage: decalage); if !Task.isCancelled { x = r } }
        .alert("Le PDF n'a pas pu être créé", isPresented: $echec) { Button("OK") {} } message: { Text("Vérifie l'espace libre de ton iPhone, puis réessaie.") }
    }
}

/// Rapport en pages A4. Les textes restent des textes : ils se cherchent et se copient.
enum PDFRapport {
    private static let page = CGSize(width: 595, height: 842), marge: CGFloat = 36, espace: CGFloat = 12

    static func ecrire(_ x: Rapport, dossier: URL = .temporaryDirectory) -> URL? {
        let entete = AnyView(VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "KazÉchecs").font(.largeTitle.bold()).fontDesign(.serif).foregroundStyle(Palette.encre)
            Frise()
            Text("Rapport du \(x.dates)").font(.headline).foregroundStyle(Palette.encreDouce)
        })
        let url = dossier.appending(path: "KazEchecs-semaine-\(x.r.semaine.lowerBound.jourISO).pdf")
        var cadre = CGRect(origin: .zero, size: page)
        guard let c = CGContext(url as CFURL, mediaBox: &cadre, nil) else { return nil }
        var y = marge
        c.beginPDFPage(nil)
        for v in [entete] + SectionsRapport(x: x).toutes {
            // Papier blanc : le PDF ne suit pas le thème sombre.
            let r = ImageRenderer(content: v.frame(width: page.width - 2 * marge).environment(\.colorScheme, .light).environment(\.dynamicTypeSize, .medium).environment(\.locale, Locale(identifier: "fr")))
            r.render { t, dessiner in
                if y > marge, y + t.height > page.height - marge { c.endPDFPage(); c.beginPDFPage(nil); y = marge }
                // Une section plus haute qu'une page est réduite.
                let k = min(1, (page.height - 2 * marge) / max(1, t.height))
                c.saveGState()
                c.translateBy(x: marge, y: page.height - y - t.height * k); c.scaleBy(x: k, y: k)
                dessiner(c)
                c.restoreGState()
                y += t.height * k + espace
            }
        }
        c.endPDFPage(); c.closePDF()
        return url
    }
}
