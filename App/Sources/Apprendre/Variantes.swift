import Contenus
import ReglesEchecs
import SwiftUI

/// Toutes les lignes d'une ouverture réunies : on choisit la suite, ou on revient en arrière.
struct ArbreOuvertureVue: View {
    let o: Ouverture
    @State private var joues: [Coup] = []
    var body: some View {
        let a = ArbreVariantes(o.lignes), g = Partie(coupsUCI: joues.map(\.uci)) ?? Partie(), p = g.position, l = a.compatibles(joues), s = a.suites(apres: joues)
        EcranEchiquier(espace: 8) {
            EchiquierVue(position: p, orientation: o.couleur, dernierCoup: joues.last, fleches: s.map { Fleche($0.coup) },
                         camps: s.isEmpty ? [] : [p.trait], surCoup: { c in if s.contains(where: { $0.coup == c }) { avancer(c, p) } else { Retours.commun.jouer(.faux) } }).cadreEchiquier()
            HStack {
                Button("Début", systemImage: "backward.end") { joues = [] }.disabled(joues.isEmpty)
                Spacer()
                Button("Coup précédent", systemImage: "chevron.left") { joues.removeLast() }.disabled(joues.isEmpty).accessibilityIdentifier("arbre-retour")
            }.buttonStyle(.bordered).controlSize(.large).padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let t = l.lazy.compactMap({ o.lignes[$0].note(joues.count) }).first { Bulle(texte: Text(verbatim: t)) }
                    if s.isEmpty { Bulle(texte: Text("Fin de la variante. La suite se joue avec les plans de l'ouverture."), ton: .juste) }
                    else {
                        TitreSection(s.count > 1 ? "Choisis une suite" : "La suite")
                        ForEach(s) { x in
                            Button { avancer(x.coup, p) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: "\(p.numeroCoup)\(p.trait == .blanc ? "." : "…") \(noter(x.coup, dans: p))").font(.title3.bold().monospacedDigit()).foregroundStyle(Palette.encre)
                                    Text(verbatim: x.lignes.map { o.lignes[$0].nom }.joined(separator: ", ")).font(.footnote).foregroundStyle(Palette.encreDouce).multilineTextAlignment(.leading)
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Palette.carte, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.trait) }
                            }.buttonStyle(.plain).accessibilityIdentifier("suite-\(x.coup.uci)")
                        }
                    }
                }.padding(.horizontal, 14).padding(.bottom, 16)
            }
        }
        .fondIle().compterLeTemps().navigationTitle("Arbre des variantes").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
    }
    private func avancer(_ c: Coup, _ p: Position) { Retours.commun.jouer(c, dans: p); joues.append(c) }
}

/// Entraînement où l'adversaire choisit chaque fois une autre variante parmi celles de l'ouverture ou du répertoire.
struct EntrainementVarieVue: View {
    var titre: String
    var camp: Couleur
    var lignes: [LigneRepertoire]
    @Environment(\.dismiss) private var fermer
    @State private var joues: [Coup] = []
    @State private var vues: Set<Int> = []
    @State private var erreurs = 0
    @State private var fleche: Coup?
    @State private var message: String?
    @State private var bloque = false

    private var arbre: ArbreVariantes { ArbreVariantes(lignes.map { $0.coups.compactMap { Coup(uci: $0) } }) }
    var body: some View {
        let a = arbre, p = (Partie(coupsUCI: joues.map(\.uci)) ?? Partie()).position, s = a.suites(apres: joues), l = a.compatibles(joues), fini = s.isEmpty
        EcranEchiquier(espace: 10) {
            EchiquierVue(position: p, orientation: camp, dernierCoup: joues.last, fleches: fleche.map { [Fleche($0)] } ?? [], camps: fini || bloque || p.trait != camp ? [] : [camp], surCoup: { jouer($0, p, s) }).cadreEchiquier()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Variantes vues : \(vues.count) sur \(lignes.count)").font(.caption.bold()).foregroundStyle(Palette.encreDouce)
                    if l.count == 1 { Text(verbatim: lignes[l[0]].nom).font(.headline) }
                    if let message { Bulle(texte: Text(verbatim: message), ton: .faux) }
                    else if let t = l.lazy.compactMap({ lignes[$0].notes[String(joues.count)] }).first { Bulle(texte: Text(verbatim: t)) }
                    if fini {
                        Bulle(texte: erreurs == 0 ? Text("Ligne connue par cœur !") : Text("Ligne terminée, avec \(erreurs) erreurs."), ton: erreurs == 0 ? .juste : .attention)
                        Button(vues.count < lignes.count ? "Variante suivante" : "Recommencer") { recommencer() }.buttonStyle(.principal).accessibilityIdentifier("variante-suivante")
                        Button("Terminer") { fermer() }.buttonStyle(.secondaire)
                    } else {
                        Text(p.trait == camp ? "À toi de jouer." : "L'adversaire choisit sa réponse…").foregroundStyle(Palette.encreDouce)
                        Button("Montrer le coup") { erreurs += 1; fleche = conseil(a) }.buttonStyle(.secondaire).disabled(bloque || p.trait != camp)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.bottom, 16)
            }
        }
        .fondIle().compterLeTemps().navigationTitle(titre).navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onAppear { adverse() }
    }
    /// Coup d'une variante encore jamais vue, si possible.
    private func conseil(_ a: ArbreVariantes) -> Coup? { var g = SystemRandomNumberGenerator(); return a.reponse(apres: joues, vues: vues, &g) }
    private func recommencer() {
        if vues.count >= lignes.count { vues = [] }
        joues = []; erreurs = 0; fleche = nil; message = nil
        adverse()
    }
    private func jouer(_ c: Coup, _ p: Position, _ s: [ArbreVariantes.Suite]) {
        guard s.contains(where: { $0.coup == c }) else {
            erreurs += 1; Retours.commun.jouer(.faux)
            message = String(localized: "\(noter(c, dans: p)) ne fait pas partie de ces variantes."); return
        }
        fleche = nil; message = nil
        poser(c, p); adverse()
    }
    private func poser(_ c: Coup, _ p: Position) {
        Retours.commun.jouer(c, dans: p)
        joues.append(c)
        let a = arbre
        // Ligne terminée : elle compte comme vue, même si une autre passe par les mêmes coups.
        if a.suites(apres: joues).isEmpty {
            vues.formUnion(a.compatibles(joues))
            Magasin.commun.noter { $0.puzzles += 1 }
        }
    }
    private func adverse() {
        let a = arbre, p = (Partie(coupsUCI: joues.map(\.uci)) ?? Partie()).position
        guard p.trait != camp, !bloque, let c = conseil(a) else { return }
        bloque = true
        Task {
            try? await Task.sleep(for: .milliseconds(Essais.actifs ? 50 : 500))
            poser(c, p); bloque = false
        }
    }
}
