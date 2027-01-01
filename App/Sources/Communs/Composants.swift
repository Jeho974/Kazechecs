import Moteurs
import ReglesEchecs
import SwiftUI

/// Notation d'un coup selon le réglage choisi.
func noter(_ c: Coup, dans p: Position) -> String { Notation.san(c, dans: p, style: Reglages.commun.notation) }

/// Bandeau de coups défilant, chaque coup ramène à sa position.
struct RubanCoups: View {
    var partie: Partie
    /// Demi-coup affiché (0 : départ).
    var indice: Int
    var teinte: (Int) -> Color? = { _ in nil }
    var choisir: (Int) -> Void
    var body: some View {
        ScrollViewReader { d in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(partie.coups.enumerated()), id: \.offset) { i, c in
                        let p = partie.positions[i]
                        if p.trait == .blanc || i == 0 {
                            Text(verbatim: "\(p.numeroCoup)\(p.trait == .blanc ? "." : "…")").font(.footnote.monospacedDigit()).foregroundStyle(Palette.encreDouce).padding(.leading, 6)
                                .accessibilityHidden(true)
                        }
                        Button { choisir(i + 1) } label: {
                            HStack(spacing: 3) {
                                if let t = teinte(i) { Circle().fill(t).frame(width: 7, height: 7) }
                                Text(verbatim: noter(c, dans: p)).font(.callout.weight(indice == i + 1 ? .bold : .regular))
                            }
                            .padding(.horizontal, 8).frame(minHeight: 34)
                            .background(indice == i + 1 ? Palette.lagon.opacity(0.18) : .clear, in: .rect(cornerRadius: 8))
                        }
                        .buttonStyle(.plain).foregroundStyle(Palette.encre)
                        .accessibilityLabel(Text(verbatim: Notation.vocal(c, dans: p)))
                        .accessibilityAddTraits(indice == i + 1 ? .isSelected : [])
                        .id(i + 1)
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(minHeight: 38)
            .onChange(of: indice, initial: true) { withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.15)) { d.scrollTo(indice, anchor: .center) } }
        }
        .accessibilityIdentifier("ruban")
    }
}

/// Début, précédent, suivant, fin.
struct Navigation: View {
    @Binding var indice: Int
    var total: Int
    var body: some View {
        HStack(spacing: 0) {
            bouton("backward.end.fill", "Début de la partie", .upArrow, indice > 0) { indice = 0 }
            bouton("chevron.left", "Coup précédent", .leftArrow, indice > 0) { indice -= 1 }
            bouton("chevron.right", "Coup suivant", .rightArrow, indice < total) { indice += 1 }
            bouton("forward.end.fill", "Fin de la partie", .downArrow, indice < total) { indice = total }
        }
    }
    private func bouton(_ s: String, _ l: LocalizedStringKey, _ touche: KeyEquivalent, _ actif: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: s).font(.title3).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }
            .keyboardShortcut(touche, modifiers: []).disabled(!actif).accessibilityLabel(l)
    }
}

/// Barre d'évaluation horizontale : part des Blancs à gauche, valeur écrite.
struct BarreEvaluation: View {
    var evaluation: Evaluation?
    @Environment(\.accessibilityReduceMotion) private var animationsReduites
    var body: some View {
        let g = evaluation?.probabiliteDeGain ?? 0.5
        HStack(spacing: 8) {
            GeometryReader { r in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color(hex: 0x3A3F42))
                    Rectangle().fill(.white).frame(width: r.size.width * g)
                    Rectangle().fill(Palette.letchi).frame(width: 1.5).offset(x: r.size.width / 2)
                }
            }
            .frame(height: 12).clipShape(.capsule).overlay { Capsule().strokeBorder(Palette.encreDouce.opacity(0.7)) }
            .animation(animationsReduites ? nil : .easeOut(duration: 0.25), value: g)
            Text(verbatim: evaluation?.texte ?? "…").font(.subheadline.bold().monospacedDigit()).foregroundStyle(Palette.encre).frame(minWidth: 52, alignment: .trailing)
        }
        .accessibilityElement()
        .accessibilityLabel("Évaluation")
        .accessibilityValue(Text(verbatim: evaluation.map { "\($0.texte), \(Int(g * 100)) % pour les Blancs" } ?? "…"))
    }
}

/// Pièces capturées et avantage matériel.
struct Captures: View {
    var position: Position
    var depart: Position
    var camp: Couleur
    var body: some View {
        let prises = [TypePiece.dame, .tour, .fou, .cavalier, .pion].flatMap { t in
            Array(repeating: t, count: max(0, depart.nombre(t, camp.adverse) - position.nombre(t, camp.adverse)))
        }
        let avance = position.materiel(camp) - position.materiel(camp.adverse)
        HStack(spacing: -5) {
            ForEach(Array(prises.enumerated()), id: \.offset) { _, t in
                Image(Reglages.commun.jeuPieces.image(Piece(t, camp.adverse))).resizable().scaledToFit().frame(width: 18, height: 18)
            }
            if avance > 0 { Text(verbatim: "+\(avance)").font(.caption.bold()).foregroundStyle(Palette.encreDouce).padding(.leading, 9) }
        }
        // Rien à montrer : le nom reste centré face au portrait.
        .frame(height: prises.isEmpty && avance <= 0 ? 0 : 18)
        .accessibilityElement()
        .accessibilityLabel(avance > 0 ? Text("Avantage matériel : \(avance)") : Text(verbatim: ""))
        .accessibilityHidden(avance <= 0)
    }
}

struct Pastille: View {
    var texte: LocalizedStringKey
    var symbole: String?
    var couleur = Palette.lagon
    var body: some View {
        HStack(spacing: 4) {
            if let symbole { Image(systemName: symbole).imageScale(.small) }
            Text(texte)
        }
        .font(.caption.weight(.semibold)).foregroundStyle(couleur)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(couleur.opacity(0.13), in: .capsule)
    }
}

/// Ligne d'accès à un écran, avec symbole, titre et sous-titre.
struct LigneAcces: View {
    var symbole: String
    var titre: Text
    var detail: Text?
    var couleur = Palette.lagon
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbole).font(.title3).foregroundStyle(couleur).frame(width: 44, height: 44)
                .background(couleur.opacity(0.13), in: .rect(cornerRadius: 12)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                titre.font(.headline).foregroundStyle(Palette.encre)
                if let detail { detail.font(.subheadline).foregroundStyle(Palette.encreDouce) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Palette.encreDouce).accessibilityHidden(true)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Portrait d'un adversaire : symbole sur un médaillon coloré.
struct Portrait: View {
    var symbole: String
    var niveau: Int
    var taille: CGFloat = 46
    var body: some View {
        let c = niveau < 1100 ? Palette.fougere : niveau < 1700 ? Palette.lagon : niveau < 2300 ? Palette.curcuma : Palette.letchi
        Image(systemName: symbole).font(.system(size: taille * 0.44, weight: .medium)).foregroundStyle(c)
            .frame(width: taille, height: taille).background(c.opacity(0.14), in: .circle)
            .overlay { Circle().strokeBorder(c.opacity(0.5), lineWidth: 1.5) }.accessibilityHidden(true)
    }
}

/// Message du coach.
struct Bulle: View {
    enum Ton { case neutre, juste, faux, attention }
    var texte: Text
    var ton = Ton.neutre
    private var couleur: Color { switch ton { case .neutre: Palette.lagon; case .juste: Palette.fougere; case .faux: Palette.letchi; case .attention: Palette.curcuma } }
    private var symbole: String { switch ton { case .neutre: "text.bubble"; case .juste: "checkmark.circle.fill"; case .faux: "xmark.circle.fill"; case .attention: "exclamationmark.triangle.fill" } }
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbole).font(.title3).foregroundStyle(couleur).accessibilityHidden(true)
            texte.font(.body).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(couleur.opacity(0.1), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(couleur.opacity(0.35)) }
        .accessibilityElement(children: .combine)
    }
}

/// Échiquier miniature, non interactif.
struct MiniEchiquier: View {
    var position: Position
    var orientation: Couleur = .blanc
    var body: some View {
        let r = Reglages.commun
        GeometryReader { g in
            let k = min(g.size.width, g.size.height) / 8
            ZStack(alignment: .topLeading) {
                FondEchiquier(theme: r.themeEchiquier, orientation: orientation, coordonnees: false)
                ForEach(position.pieces, id: \.0) { c, p in
                    Image(r.jeuPieces.image(p)).resizable().scaledToFit().frame(width: k * 0.95, height: k * 0.95)
                        .position(x: (CGFloat(orientation == .blanc ? c.colonne : 7 - c.colonne) + 0.5) * k, y: (CGFloat(orientation == .blanc ? 7 - c.rangee : c.rangee) + 0.5) * k)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 5)).accessibilityHidden(true)
    }
}

struct BarreProgression: View {
    var valeur: Double
    var couleur = Palette.lagon
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(couleur.opacity(0.16))
                Capsule().fill(couleur).frame(width: max(valeur > 0 ? 8 : 0, g.size.width * min(1, max(0, valeur))))
            }
        }
        .frame(height: 8)
        // Barre fine à l'œil, zone confortable pour VoiceOver.
        .contentShape(.accessibility, Rectangle().inset(by: -18))
        .accessibilityElement().accessibilityLabel("Progression").accessibilityValue(Text(min(1, max(0, valeur)), format: .percent.precision(.fractionLength(0))))
    }
}
