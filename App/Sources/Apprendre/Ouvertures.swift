import Contenus
import Progression
import ReglesEchecs
import SwiftUI

extension LigneRepertoire {
    init(_ l: Ouverture.Ligne, de o: Ouverture, camp: Couleur) { self.init(nom: l.nom, ouverture: o.nom, camp: camp, coups: l.coups, notes: l.notes) }
    var id: String { "ouverture-\(camp == .blanc ? "b" : "n")-\(coups.joined())" }
    var partie: Partie { Partie(coupsUCI: coups) ?? Partie() }
    var rayon: RayonRepertoire { RayonRepertoire(camp: camp, coups: coups) }
}
enum Repertoire {
    static var cartes: [(carte: Revision, ligne: LigneRepertoire)] {
        Magasin.commun.cartes.values.compactMap { c in if case .ouverture(let l) = c.sujet { (c, l) } else { nil } }.sorted { ($0.ligne.ouverture, $0.ligne.nom) < ($1.ligne.ouverture, $1.ligne.nom) }
    }
    static var dues: [(carte: Revision, ligne: LigneRepertoire)] { cartes.filter { $0.carte.suivi.estDue() } }
    /// Lignes retenues d'une même partie du répertoire, prêtes pour un entraînement varié.
    static func lignes(_ r: RayonRepertoire) -> [LigneRepertoire] { cartes.map(\.ligne).filter { $0.rayon == r } }
    static func contient(_ l: LigneRepertoire) -> Bool { Magasin.commun.cartes[l.id] != nil }
    static func basculer(_ l: LigneRepertoire) {
        if let c = Magasin.commun.cartes[l.id] { Magasin.commun.supprimer(c) } else { Magasin.commun.enregistrer(Revision(id: l.id, sujet: .ouverture(l), suivi: CarteRevision())) }
    }
}

struct OuverturesVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let dues = Repertoire.dues.count
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Carte {
                    Button { nav.apprendre.append(.revisionOuvertures) } label: { LigneAcces(symbole: "arrow.counterclockwise", titre: Text("Réviser mon répertoire"), detail: Text(dues == 0 ? "À jour" : "\(dues) lignes à revoir")) }
                    Divider()
                    Button { nav.apprendre.append(.repertoire) } label: { LigneAcces(symbole: "bookmark", titre: Text("Mon répertoire"), detail: Text("\(Repertoire.cartes.count) lignes retenues")) }
                }.buttonStyle(.plain)
                ForEach([("Ouvertures des Blancs", Couleur.blanc), ("Défenses des Noirs", .noir)], id: \.0) { t, c in
                    TitreSection("\(t)")
                    ForEach(Contenus.ouvertures.filter { $0.couleur == c }) { o in
                        Button { nav.apprendre.append(.ouverture(o.id)) } label: {
                            HStack(spacing: 14) {
                                MiniEchiquier(position: o.lignes[0].partie.positions[min(6, o.lignes[0].coups.count)], orientation: c).frame(width: 74)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: o.nom).font(.headline).foregroundStyle(Palette.encre)
                                    Text(verbatim: "\(o.famille) · \(o.eco)").font(.footnote).foregroundStyle(Palette.encreDouce)
                                    Pastille(texte: "\(o.niveau.nom)")
                                }.multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(10).background(Palette.carte, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.trait) }
                        }.buttonStyle(.plain).accessibilityIdentifier("ouverture-\(o.id)")
                    }
                }
            }
            .padding(16)
        }
        .fondIle().navigationTitle("Ouvertures").navigationBarTitleDisplayMode(.inline)
    }
}
struct OuvertureVue: View {
    let o: Ouverture
    @Environment(Navigateur.self) private var nav
    @State private var varie = false
    @State private var cases = false
    @State private var ligne = 0
    @State private var rang = 0
    @State private var entrainement: LigneRepertoire?
    var body: some View {
        let l = o.lignes[ligne], g = l.partie
        // Au changement de ligne, le rang mémorisé peut dépasser la nouvelle.
        let rang = min(self.rang, g.coups.count)
        EcranEchiquier(espace: 8) {
            EchiquierVue(position: g.positions[rang], orientation: o.couleur, dernierCoup: rang > 0 ? g.coups[rang - 1] : nil,
                         marques: cases ? Dictionary(uniqueKeysWithValues: o.cases.compactMap { Case($0).map { ($0, .attention) } }) : [:]).cadreEchiquier()
            RubanCoups(partie: g, indice: rang, teinte: { l.note($0 + 1) == nil ? nil : Palette.curcuma }) { self.rang = $0 }
            Navigation(indice: $rang, total: g.coups.count)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // La dernière note rencontrée reste affichée jusqu'à la suivante.
                    if let t = (0...rang).reversed().lazy.compactMap({ l.note($0) }).first { Bulle(texte: Text(verbatim: t), ton: l.piege != nil && rang == g.coups.count ? .attention : .neutre) }
                    Picker("Ligne", selection: $ligne) { ForEach(o.lignes.indices, id: \.self) { Text(verbatim: (o.lignes[$0].piege == nil ? "" : "⚠︎ ") + o.lignes[$0].nom).tag($0) } }
                    if let p = l.piege { Pastille(texte: p == "blancs" ? "Piège tendu par les Blancs" : "Piège tendu par les Noirs", symbole: "exclamationmark.triangle", couleur: Palette.curcuma) }
                    let r = LigneRepertoire(l, de: o, camp: o.couleur)
                    HStack {
                        Button("M'entraîner") { entrainement = r }.buttonStyle(.principal)
                        Button(Repertoire.contient(r) ? "Retirer" : "Retenir") { Repertoire.basculer(r) }.buttonStyle(.secondaire).accessibilityHint("Ajoute ou retire la ligne de ton répertoire")
                    }
                    Carte {
                        Button { nav.apprendre.append(.arbre(o.id)) } label: { LigneAcces(symbole: "arrow.triangle.branch", titre: Text("Arbre des variantes"), detail: Text("Explore toutes les suites, coup par coup")) }.accessibilityIdentifier("arbre")
                        if o.lignesUtiles.count > 1 {
                            Divider()
                            Button { varie = true } label: { LigneAcces(symbole: "shuffle", titre: Text("Entraînement varié"), detail: Text("L'adversaire change de réponse à chaque fois")) }.accessibilityIdentifier("varie")
                        }
                    }.buttonStyle(.plain)
                    Carte {
                        TitreSection("L'idée")
                        Text(verbatim: o.idee)
                        Text(verbatim: o.origine).font(.subheadline).foregroundStyle(Palette.encreDouce)
                        Pastille(texte: "Conseillée au niveau \(o.niveau.nom)", symbole: "graduationcap")
                    }
                    plan("Plan des Blancs", o.planBlancs)
                    plan("Plan des Noirs", o.planNoirs)
                    plan("Erreurs fréquentes", o.erreurs, "exclamationmark.triangle", Palette.curcuma)
                    Carte {
                        TitreSection("Cases importantes")
                        Text(verbatim: o.cases.joined(separator: " · ")).font(.headline.monospaced())
                        Toggle("Les montrer sur l'échiquier", isOn: $cases)
                    }
                    Carte { TitreSection("Vers le milieu de jeu"); Text(verbatim: o.suite) }
                    let parties = o.parties.compactMap { i in Contenus.celebres.first { $0.id == i } }
                    if !parties.isEmpty {
                        Carte {
                            TitreSection("Parties à revoir")
                            ForEach(parties) { p in Button { nav.apprendre.append(.celebre(p.id)) } label: { LigneAcces(symbole: "trophy", titre: Text(verbatim: p.titre), detail: Text(verbatim: "\(p.blancs) – \(p.noirs), \(p.annee)")) } }
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.bottom, 16)
            }
        }
        .fondIle().navigationTitle(o.nom).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onChange(of: ligne) { self.rang = 0 }
        .navigationDestination(item: $entrainement) { r in EntrainementLigneVue(ligne: r) { _ in entrainement = nil } }
        .navigationDestination(isPresented: $varie) { EntrainementVarieVue(titre: o.nom, camp: o.couleur, lignes: o.lignesUtiles.map { LigneRepertoire($0, de: o, camp: o.couleur) }) }
    }
    private func plan(_ t: LocalizedStringKey, _ l: [String], _ symbole: String = "arrow.right", _ couleur: Color = Palette.lagon) -> some View {
        Carte { TitreSection(t); ForEach(l, id: \.self) { x in Label { Text(verbatim: x) } icon: { Image(systemName: symbole).foregroundStyle(couleur) } } }
    }
}

/// Rejouer une ligne de mémoire : l'app joue l'adversaire.
struct EntrainementLigneVue: View {
    var ligne: LigneRepertoire
    var surFin: (CarteRevision.Reponse) -> Void
    @State private var rang = 0
    @State private var erreurs = 0
    @State private var fleche: Coup?
    @State private var message: String?
    @State private var bloque = false
    var body: some View {
        let g = ligne.partie, fini = rang >= g.coups.count
        EcranEchiquier(espace: 10) {
            EchiquierVue(position: g.positions[rang], orientation: ligne.camp, dernierCoup: rang > 0 ? g.coups[rang - 1] : nil, fleches: fleche.map { [Fleche($0)] } ?? [],
                         camps: fini || bloque || g.positions[rang].trait != ligne.camp ? [] : [ligne.camp], surCoup: jouer).cadreEchiquier()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: ligne.ouverture).font(.caption.bold()).foregroundStyle(Palette.encreDouce)
                    Text(verbatim: ligne.nom).font(.headline)
                    BarreProgression(valeur: Double(rang) / Double(max(1, g.coups.count)))
                    if let message { Bulle(texte: Text(verbatim: message), ton: .faux) } else if let t = ligne.notes[String(rang)] { Bulle(texte: Text(verbatim: t)) }
                    if fini {
                        Bulle(texte: erreurs == 0 ? Text("Ligne connue par cœur !") : Text("Ligne terminée, avec \(erreurs) erreurs."), ton: erreurs == 0 ? .juste : .attention)
                        Button("Continuer") { surFin(erreurs == 0 ? .facile : erreurs == 1 ? .hesitation : .oubli) }.buttonStyle(.principal).accessibilityIdentifier("continuer")
                    } else { Button("Montrer le coup") { erreurs += 1; fleche = g.coups[rang] }.buttonStyle(.secondaire).disabled(bloque || g.positions[rang].trait != ligne.camp) }
                }.padding(.horizontal, 14)
            }
        }
        .fondIle().compterLeTemps().navigationTitle("Entraînement").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onAppear { adverse() }
    }
    private func jouer(_ c: Coup) {
        let g = ligne.partie
        guard rang < g.coups.count else { return }
        if c == g.coups[rang] { fleche = nil; message = nil; avancer(); adverse() }
        else { erreurs += 1; Retours.commun.jouer(.faux); message = String(localized: "\(noter(c, dans: g.positions[rang])) n'est pas le coup de cette ligne.") }
    }
    private func avancer() { let g = ligne.partie; Retours.commun.jouer(g.coups[rang], dans: g.positions[rang]); rang += 1 }
    private func adverse() {
        let g = ligne.partie
        guard rang < g.coups.count, g.positions[rang].trait != ligne.camp, !bloque else { return }
        bloque = true
        Task { try? await Task.sleep(for: .milliseconds(500)); avancer(); bloque = false }
    }
}

struct RepertoireVue: View {
    @State private var entrainement: LigneRepertoire?
    @State private var varie: RayonRepertoire?
    var body: some View {
        let l = Repertoire.cartes
        List {
            if l.isEmpty { ContentUnavailableView("Répertoire vide", systemImage: "bookmark", description: Text("Ouvre une famille d'ouvertures et touche « Retenir » pour l'ajouter ici.")).listRowBackground(Color.clear) }
            ForEach(RayonRepertoire.allCases) { r in
                let m = l.filter { $0.ligne.rayon == r }
                if m.isEmpty, !l.isEmpty { Section(r.nom) { Text("Rien de retenu ici pour l'instant.").foregroundStyle(Palette.encreDouce) }.listRowBackground(Palette.carte) }
                if !m.isEmpty {
                    Section(r.nom) {
                        if m.count > 1 { Button("Entraînement varié", systemImage: "shuffle") { varie = r } }
                        ForEach(m, id: \.carte.id) { x in
                            Button { entrainement = x.ligne } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(verbatim: x.ligne.nom).font(.headline).foregroundStyle(Palette.encre)
                                    Text(verbatim: x.ligne.ouverture).font(.footnote).foregroundStyle(Palette.encreDouce)
                                    if x.carte.suivi.estDue() { Text("À revoir").font(.caption.bold()).foregroundStyle(Palette.curcuma) }
                                    else { Text("Prochaine révision le \(x.carte.date, format: .dateTime.day().month())").font(.caption).foregroundStyle(Palette.encreDouce) }
                                }
                            }
                            .swipeActions { Button("Retirer", role: .destructive) { Magasin.commun.supprimer(x.carte) } }
                        }
                    }.listRowBackground(Palette.carte)
                }
            }
        }
        .scrollContentBackground(.hidden).fondIle().navigationTitle("Mon répertoire").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $entrainement) { r in EntrainementLigneVue(ligne: r) { _ in entrainement = nil } }
        .navigationDestination(item: $varie) { r in EntrainementVarieVue(titre: r.nom, camp: r == .blancs ? .blanc : .noir, lignes: Repertoire.lignes(r)) }
    }
}

struct RevisionOuverturesVue: View {
    var maximum = 50
    var surFin: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @State private var file: [Revision]?
    @State private var faites = 0
    var body: some View {
        Group {
            if let c = file?.first, case .ouverture(let l) = c.sujet {
                EntrainementLigneVue(ligne: l) { r in
                    var n = c; n.suivi = c.suivi.apres(r); Magasin.commun.enregistrer(n)
                    Magasin.commun.noter { $0.puzzles += 1 }
                    faites += 1; file!.removeFirst()
                }.id(c.id)
            } else if file != nil {
                VStack(spacing: 16) {
                    ContentUnavailableView(faites > 0 ? "Révision terminée" : "Répertoire à jour", systemImage: "checkmark.seal", description: Text(faites > 0 ? "\(faites) lignes révisées." : "Aucune ligne à revoir pour l'instant."))
                    Button("Continuer") { if let surFin { surFin() } else { fermer() } }.buttonStyle(.principal).padding()
                }
            }
        }
        .fondIle().navigationTitle("Révision").navigationBarTitleDisplayMode(.inline)
        .onAppear { if file == nil { file = Array(Repertoire.dues.map(\.carte).prefix(maximum)) } }
    }
}
