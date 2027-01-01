import ReglesEchecs
import SwiftUI

/// Exercices de vision de l'échiquier.
struct VisionVue: View {
    @Environment(Navigateur.self) private var nav
    var body: some View {
        let d = Profil.commun.d
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Voir l'échiquier sans réfléchir libère ton attention pour le reste.").foregroundStyle(Palette.encreDouce)
                Carte {
                    NavigationLink { TrouverCaseVue() } label: { LigneAcces(symbole: "scope", titre: Text("Trouve la case"), detail: Text("30 secondes · record : \(d.recordCases)")) }
                    Divider()
                    NavigationLink { CouleurCaseVue() } label: { LigneAcces(symbole: "circle.lefthalf.filled", titre: Text("Claire ou foncée ?"), detail: Text("30 secondes · record : \(d.recordCouleurs)")) }
                    Divider()
                    NavigationLink { CavalierVue() } label: { LigneAcces(symbole: "point.topleft.down.to.point.bottomright.curvepath", titre: Text("Trajet du cavalier"), detail: Text("Atteins la case en un minimum de sauts")) }
                    Divider()
                    Button { nav.ouvrir(.aveugle) } label: { LigneAcces(symbole: "eye.slash", titre: Text("Partie à l'aveugle"), detail: Text("Les pièces sont masquées")) }
                }.buttonStyle(.plain)
            }
            .padding(16)
        }
        .fondIle().navigationTitle("Vision").navigationBarTitleDisplayMode(.inline)
    }
}

/// Position vide, avec éventuellement une seule pièce.
private func vide(_ s: String = "8/8/8/8/8/8/8/8") -> Position { (try? Position(fen: "\(s) w - - 0 1", verifier: false)) ?? Position() }

private struct Chrono<Jeu: View>: View {
    var record: Int
    @Binding var score: Int
    var surRecord: (Int) -> Void
    @ViewBuilder var jeu: Jeu
    @State private var fin: Date?
    @State private var termine = false
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Pastille(texte: "Score \(score)", couleur: Palette.fougere)
                Spacer()
                if let fin { Text(timerInterval: Date.now...max(.now, fin), countsDown: true).font(.title2.bold().monospacedDigit()).foregroundStyle(Palette.letchi) }
            }.padding(.horizontal, 14)
            if fin != nil { jeu }
            else {
                Carte {
                    if termine { Text(score > record ? "Nouveau record : \(score) !" : "Score : \(score)").font(.title2.bold()).fontDesign(.serif) }
                    Text("Tu as 30 secondes. Va vite, mais sans te tromper.")
                    Button(termine ? "Recommencer" : "Commencer") { score = 0; termine = false; fin = .now + 30 }.buttonStyle(.principal)
                }.padding(14)
            }
            Spacer()
        }
        .padding(.top, 10).fondIle().compterLeTemps().toolbar(.hidden, for: .tabBar)
        .task(id: fin) {
            guard fin != nil else { return }
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled else { return }
            fin = nil; termine = true
            Retours.commun.jouer(score > record ? .victoire : .nulle)
            if score > record { surRecord(score) }
        }
    }
}

struct TrouverCaseVue: View {
    @State private var score = 0
    @State private var cible = Case.toutes.randomElement()!
    @State private var marque: [Case: Marque] = [:]
    @State private var orientation = Couleur.blanc
    @State private var record = Profil.commun.d.recordCases
    var body: some View {
        Chrono(record: record, score: $score, surRecord: { Profil.commun.d.recordCases = $0 }) {
            Text(verbatim: cible.nom).font(.system(size: 52, weight: .bold, design: .serif)).foregroundStyle(Palette.lagon).accessibilityLabel("Touche la case \(cible.nom)")
            EchiquierVue(position: vide(), orientation: orientation, marques: marque, surCase: toucher).cadreEchiquier()
            Button("Retourner l'échiquier") { orientation = orientation.adverse }
        }
        .navigationTitle("Trouve la case").navigationBarTitleDisplayMode(.inline)
    }
    private func toucher(_ c: Case) {
        if c == cible {
            score += 1; marque = [:]; Retours.commun.jouer(.coup)
            cible = Case.toutes.filter { $0 != cible }.randomElement()!
        } else { marque = [c: .faux]; Retours.commun.jouer(.faux) }
    }
}

struct CouleurCaseVue: View {
    @State private var score = 0
    @State private var cible = Case.toutes.randomElement()!
    @State private var retour: String?
    @State private var record = Profil.commun.d.recordCouleurs
    var body: some View {
        Chrono(record: record, score: $score, surRecord: { Profil.commun.d.recordCouleurs = $0 }) {
            Text(verbatim: cible.nom).font(.system(size: 84, weight: .bold, design: .serif)).foregroundStyle(Palette.encre).padding(.vertical, 30)
            HStack(spacing: 12) {
                bouton("Claire", true)
                bouton("Foncée", false)
            }.padding(.horizontal, 14)
            Text(verbatim: retour ?? " ").foregroundStyle(Palette.letchi).font(.headline)
        }
        .navigationTitle("Claire ou foncée ?").navigationBarTitleDisplayMode(.inline)
    }
    private func bouton(_ t: LocalizedStringKey, _ claire: Bool) -> some View {
        let th = Reglages.commun.themeEchiquier
        return Button {
            if cible.estClaire == claire { score += 1; retour = nil; Retours.commun.jouer(.coup) }
            else { retour = cible.estClaire ? String(localized: "\(cible.nom) est claire.") : String(localized: "\(cible.nom) est foncée."); Retours.commun.jouer(.faux) }
            cible = Case.toutes.filter { $0 != cible }.randomElement()!
        } label: {
            Text(t).font(.title2.bold()).foregroundStyle(Color(hex: 0x22302F)).frame(maxWidth: .infinity, minHeight: 110).background(claire ? th.claire : th.foncee, in: .rect(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.trait) }
        }.buttonStyle(.plain)
    }
}

struct CavalierVue: View {
    @State private var depart = Case("b1")!
    @State private var arrivee = Case("f6")!
    @State private var ici = Case("b1")!
    @State private var trajet: [Case] = []
    @State private var minimum = 0
    @State private var fini = false
    var body: some View {
        EcranEchiquier(espace: 14) {
            Text("Amène le cavalier en \(arrivee.nom) en \(minimum) sauts.").font(.headline).padding(.horizontal)
            EchiquierVue(position: position, marques: marques, surCase: toucher).cadreEchiquier()
            if fini {
                Bulle(texte: trajet.count == minimum ? Text("Trajet le plus court !") : Text("Arrivé en \(trajet.count) sauts : \(minimum) suffisaient."), ton: trajet.count == minimum ? .juste : .attention).padding(.horizontal, 12)
                Button("Nouveau trajet") { nouveau() }.buttonStyle(.principal).padding(.horizontal, 12)
            } else {
                Text("\(trajet.count) sauts").foregroundStyle(Palette.encreDouce)
                Button("Recommencer") { ici = depart; trajet = [] }.buttonStyle(.secondaire).padding(.horizontal, 12)
            }
            Spacer()
        }
        .padding(.top, 12).fondIle().compterLeTemps().navigationTitle("Trajet du cavalier").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .onAppear { if minimum == 0 { nouveau() } }
    }
    private var position: Position {
        let l = (0..<8).reversed().map { y -> String in
            guard y == ici.rangee else { return "8" }
            return (ici.colonne > 0 ? "\(ici.colonne)" : "") + "N" + (ici.colonne < 7 ? "\(7 - ici.colonne)" : "")
        }
        return vide(l.joined(separator: "/"))
    }
    private var marques: [Case: Marque] {
        var m: [Case: Marque] = [arrivee: fini ? .juste : .attention]
        for c in trajet.dropLast() where c != arrivee { m[c] = .trajet }
        return m
    }
    private func toucher(_ c: Case) {
        guard !fini else { return }
        guard Cases64(Attaques.piece(.cavalier, .blanc, ici, 0)).contains(c) else { if c != ici { Retours.commun.jouer(.faux) }; return }
        ici = c; trajet.append(c); Retours.commun.jouer(.coup)
        if c == arrivee { fini = true; Retours.commun.jouer(.juste) }
    }
    private func nouveau() {
        depart = Case.toutes.randomElement()!
        repeat { arrivee = Case.toutes.randomElement()!; minimum = Self.distance(depart, arrivee) } while minimum < 2
        ici = depart; trajet = []; fini = false
    }
    static func distance(_ a: Case, _ b: Case) -> Int {
        var vues: Set<Case> = [a], front: Set<Case> = [a], n = 0
        while !front.contains(b) {
            front = Set(front.flatMap { Array(Cases64(Attaques.piece(.cavalier, .blanc, $0, 0))) }).subtracting(vues)
            vues.formUnion(front); n += 1
        }
        return n
    }
}
