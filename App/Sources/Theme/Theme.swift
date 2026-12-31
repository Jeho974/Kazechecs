import SwiftUI

/// Couleurs de l'île : lagon, basalte, vanille, letchi, curcuma, tamarin.
enum Palette {
    static let lagon = Color(clair: 0x0B6E6E, sombre: 0x4FC3BC)
    static let letchi = Color(clair: 0xB3324A, sombre: 0xF0788C)
    static let curcuma = Color(clair: 0x9A6200, sombre: 0xF2B84B)
    static let fougere = Color(clair: 0x3C6E2F, sombre: 0x8CCB7A)
    static let fond = Color(clair: 0xFAF5EA, sombre: 0x15191C)
    static let carte = Color(clair: 0xFFFFFF, sombre: 0x20272B)
    static let trait = Color(clair: 0xE6DCC6, sombre: 0x344047)
    static let encre = Color(clair: 0x22302F, sombre: 0xF3EEE2)
    static let encreDouce = Color(clair: 0x5A6765, sombre: 0xB3BDBB)
    /// Texte posé sur un aplat `lagon`.
    static let surLagon = Color(clair: 0xFFFFFF, sombre: 0x0E2423)
}

nonisolated extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    /// Valeur sRVB sur 24 bits.
    var hex: UInt32 {
        var r = CGFloat.zero, v = CGFloat.zero, b = CGFloat.zero
        UIColor(self).getRed(&r, green: &v, blue: &b, alpha: nil)
        func o(_ x: CGFloat) -> UInt32 { UInt32((min(max(x, 0), 1) * 255).rounded()) }
        return o(r) << 16 | o(v) << 8 | o(b)
    }
    init(clair: UInt32, sombre: UInt32) {
        // SwiftUI résout ces couleurs depuis son fil de rendu : la fermeture ne doit pas être isolée au fil principal.
        let c = UIColor(Color(hex: clair)), s = UIColor(Color(hex: sombre))
        self.init(uiColor: UIColor { @Sendable t in t.userInterfaceStyle == .dark ? s : c })
    }
}

/// Frise de lambrequins, le bord ajouré des cases créoles.
nonisolated struct Lambrequin: Shape {
    var pas: CGFloat = 18
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = max(1, Int((r.width / pas).rounded()))
        let l = r.width / CGFloat(n)
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        let base = r.minY + r.height * 0.35
        p.addLine(to: CGPoint(x: r.maxX, y: base))
        for i in stride(from: n - 1, through: 0, by: -1) {
            let g = r.minX + CGFloat(i) * l, d = g + l, m = g + l / 2
            p.addQuadCurve(to: CGPoint(x: m, y: r.maxY), control: CGPoint(x: d - l * 0.05, y: r.maxY * 0.72 + base * 0.28))
            p.addQuadCurve(to: CGPoint(x: g, y: base), control: CGPoint(x: g + l * 0.05, y: r.maxY * 0.72 + base * 0.28))
        }
        p.closeSubpath()
        for i in 0..<n {
            let m = r.minX + (CGFloat(i) + 0.5) * l, t = r.height * 0.2
            p.addEllipse(in: CGRect(x: m - t / 2, y: base + r.height * 0.05, width: t, height: t))
        }
        return p
    }
}

struct Frise: View {
    var couleur = Palette.lagon
    var body: some View {
        Lambrequin().fill(couleur.opacity(0.85), style: FillStyle(eoFill: true)).frame(height: 12).accessibilityHidden(true)
    }
}

struct Carte<Contenu: View>: View {
    var espacement: CGFloat = 10
    @ViewBuilder var contenu: Contenu
    var body: some View {
        VStack(alignment: .leading, spacing: espacement) { contenu }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Palette.carte, in: .rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.trait, lineWidth: 1) }
    }
}

struct BoutonPrincipal: ButtonStyle {
    @Environment(\.isEnabled) private var actif
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .foregroundStyle(Palette.surLagon)
            .background(Palette.lagon.opacity(actif ? (c.isPressed ? 0.8 : 1) : 0.4), in: .rect(cornerRadius: 14))
            .contentShape(.rect)
    }
}
struct BoutonSecondaire: ButtonStyle {
    @Environment(\.isEnabled) private var actif
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .foregroundStyle(Palette.lagon.opacity(actif ? 1 : 0.4))
            .background(Palette.lagon.opacity(c.isPressed ? 0.2 : 0.1), in: .rect(cornerRadius: 14))
            .contentShape(.rect)
    }
}
extension ButtonStyle where Self == BoutonPrincipal { static var principal: BoutonPrincipal { .init() } }
extension ButtonStyle where Self == BoutonSecondaire { static var secondaire: BoutonSecondaire { .init() } }

struct TitreSection: View {
    var texte: LocalizedStringKey
    init(_ t: LocalizedStringKey) { texte = t }
    var body: some View {
        Text(texte).font(.title3.weight(.semibold)).fontDesign(.serif).foregroundStyle(Palette.encre)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Fond commun à tous les écrans.
    func fondIle() -> some View { margeLecture().background(Palette.fond.ignoresSafeArea()) }
}
