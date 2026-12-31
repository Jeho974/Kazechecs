import ReglesEchecs
import SwiftUI

/// Éditeur de position : palette de pièces, trait, roques et FEN.
struct EditeurVue: View {
    var titreAction: LocalizedStringKey = "Jouer cette position"
    var valider: (Position) -> Void
    @State private var pieces: [Case: Piece] = Dictionary(uniqueKeysWithValues: Position.initiale.pieces.map { ($0.0, $0.1) })
    @State private var outil: Outil = .main
    @State private var trait = Couleur.blanc
    @State private var roques: DroitsRoque = .tous
    @State private var texteFEN = ""
    @State private var erreur: String?
    @State private var tenue: Case?

    private enum Outil: Hashable { case main, gomme, piece(Piece) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                EchiquierVue(position: affichee, marques: tenue.map { [$0: .attention] } ?? [:], surCase: toucher)
                palette(.blanc)
                palette(.noir)
                HStack {
                    outilBouton(.main, "hand.point.up.left", "Déplacer")
                    outilBouton(.gomme, "eraser", "Effacer")
                    Button("Vider") { pieces = pieces.filter { $0.value.type == .roi } }.buttonStyle(.secondaire)
                    Button("Départ") { charger(.initiale) }.buttonStyle(.secondaire)
                }
                Text(consigne).font(.footnote).foregroundStyle(Palette.encreDouce)
                Carte {
                    Picker("Trait", selection: $trait) { Text("Aux Blancs").tag(Couleur.blanc); Text("Aux Noirs").tag(Couleur.noir) }.pickerStyle(.segmented)
                    Toggle("Petit roque blanc", isOn: droit(.petitBlanc))
                    Toggle("Grand roque blanc", isOn: droit(.grandBlanc))
                    Toggle("Petit roque noir", isOn: droit(.petitNoir))
                    Toggle("Grand roque noir", isOn: droit(.grandNoir))
                }
                Carte {
                    TitreSection("FEN")
                    TextField("Colle une FEN", text: $texteFEN, axis: .vertical).textFieldStyle(.roundedBorder).font(.footnote.monospaced()).autocorrectionDisabled().textInputAutocapitalization(.never)
                    HStack {
                        Button("Charger") { do { charger(try Position(fen: texteFEN.trimmingCharacters(in: .whitespacesAndNewlines))); erreur = nil } catch { self.erreur = error.localizedDescription } }
                            .buttonStyle(.secondaire).disabled(texteFEN.isEmpty)
                        Button("Copier la position") { UIPasteboard.general.string = affichee.fen }.buttonStyle(.secondaire)
                    }
                }
                if let erreur { Bulle(texte: Text(verbatim: erreur), ton: .faux) }
                Button(titreAction) { do { valider(try Position(fen: fen)); erreur = nil } catch { self.erreur = error.localizedDescription } }.buttonStyle(.principal)
            }
            .padding(12)
        }
        .fondIle()
        .navigationTitle("Position").navigationBarTitleDisplayMode(.inline)
    }

    private var consigne: LocalizedStringKey {
        switch outil {
        case .main: tenue == nil ? "Touche une pièce, puis sa nouvelle case." : "Touche la case d'arrivée."
        case .gomme: "Touche les pièces à retirer."
        case .piece: "Touche les cases où poser cette pièce."
        }
    }
    private var fen: String {
        var l: [String] = []
        for y in (0..<8).reversed() {
            var s = "", vides = 0
            for x in 0..<8 {
                if let p = pieces[Case(colonne: x, rangee: y)] { if vides > 0 { s += "\(vides)"; vides = 0 }; s.append(p.lettreFEN) } else { vides += 1 }
            }
            l.append(vides > 0 ? s + "\(vides)" : s)
        }
        let r = [(DroitsRoque.petitBlanc, "K"), (.grandBlanc, "Q"), (.petitNoir, "k"), (.grandNoir, "q")].filter { roques.contains($0.0) }.map(\.1).joined()
        return "\(l.joined(separator: "/")) \(trait == .blanc ? "w" : "b") \(r.isEmpty ? "-" : r) - 0 1"
    }
    private var affichee: Position { (try? Position(fen: fen, verifier: false)) ?? .initiale }
    private func charger(_ p: Position) {
        pieces = Dictionary(uniqueKeysWithValues: p.pieces.map { ($0.0, $0.1) })
        trait = p.trait; roques = p.roques
    }
    private func toucher(_ c: Case) {
        switch outil {
        case .piece(let p):
            if p.type == .roi { pieces = pieces.filter { $0.value != p } }
            pieces[c] = pieces[c] == p ? nil : p
        case .gomme: pieces[c] = nil
        case .main:
            if let t = tenue { if t != c { pieces[c] = pieces[t]; pieces[t] = nil }; tenue = nil } else if pieces[c] != nil { tenue = c }
        }
    }
    private func droit(_ d: DroitsRoque) -> Binding<Bool> {
        .init(get: { roques.contains(d) }, set: { if $0 { roques.insert(d) } else { roques.remove(d) } })
    }
    private func palette(_ c: Couleur) -> some View {
        HStack(spacing: 4) {
            ForEach([TypePiece.roi, .dame, .tour, .fou, .cavalier, .pion], id: \.self) { t in
                let p = Piece(t, c)
                Button { outil = .piece(p); tenue = nil } label: {
                    Image(Reglages.commun.jeuPieces.image(p)).resizable().scaledToFit().padding(5).frame(maxWidth: .infinity).frame(height: 50)
                        .background(outil == .piece(p) ? Palette.lagon.opacity(0.35) : Color(hex: 0xB9C4BE).opacity(0.5), in: .rect(cornerRadius: 10))
                }
                .buttonStyle(.plain).accessibilityLabel(Text(verbatim: p.nomComplet)).accessibilityAddTraits(outil == .piece(p) ? .isSelected : [])
            }
        }
    }
    private func outilBouton(_ o: Outil, _ s: String, _ l: LocalizedStringKey) -> some View {
        Button { outil = o; tenue = nil } label: {
            Image(systemName: s).frame(width: 50, height: 48).foregroundStyle(outil == o ? Palette.surLagon : Palette.lagon)
                .background(outil == o ? Palette.lagon : Palette.lagon.opacity(0.1), in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain).accessibilityLabel(l).accessibilityAddTraits(outil == o ? .isSelected : [])
    }
}
