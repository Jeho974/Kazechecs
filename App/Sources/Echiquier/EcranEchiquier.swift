import SwiftUI

/// Écran bâti autour d'un échiquier : en colonne sur iPhone, échiquier à gauche et le reste à droite dès que la place le permet.
struct EcranEchiquier<Contenu: View>: View {
    var espace: CGFloat
    private var contenu: Contenu
    @State private var large = false
    init(espace: CGFloat = 8, @ViewBuilder contenu: () -> Contenu) { self.espace = espace; self.contenu = contenu() }
    var body: some View {
        (large ? AnyLayout(CoteACote(espace: espace)) : AnyLayout(VStackLayout(spacing: espace))) { contenu }
            // Le panneau est déjà étroit : pas de marge de lecture en plus.
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .onGeometryChange(for: Bool.self) { $0.size.width >= 700 && $0.size.width > $0.size.height * 1.1 } action: { large = $0 }
    }
}

nonisolated struct EstEchiquier: LayoutValueKey { static let defaultValue = false }

/// Échiquier à gauche, aussi grand que possible ; les autres éléments s'empilent à droite.
nonisolated struct CoteACote: Layout {
    var espace: CGFloat
    static let marge: CGFloat = 12

    /// Côté de l'échiquier : il laisse au moins 280 points au texte.
    static func cote(_ s: CGSize) -> CGFloat { max(0, min(s.height - marge, s.width * 0.62, s.width - 280)) }
    /// Chaque élément reçoit sa hauteur minimale, puis les plus souples se partagent le reste.
    static func hauteurs(_ limites: [(min: CGFloat, max: CGFloat)], disponible: CGFloat) -> [CGFloat] {
        var h = limites.map(\.min), reste = max(0, disponible - h.reduce(0, +)), libres = limites.indices.filter { limites[$0].max > limites[$0].min }
        while reste > 0.5, !libres.isEmpty {
            let part = reste / CGFloat(libres.count)
            for i in libres { let a = min(part, limites[i].max - h[i]); h[i] += a; reste -= a }
            libres.removeAll { limites[$0].max - h[$0] <= 0.5 }
        }
        return h
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions(by: CGSize(width: 1000, height: 700)) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let c = Self.cote(b.size), x = b.minX + c + Self.marge * 1.5, l = max(0, b.maxX - x - Self.marge / 2)
        for v in subviews where v[EstEchiquier.self] { v.place(at: CGPoint(x: b.minX + Self.marge / 2, y: b.minY + Self.marge / 2), anchor: .topLeading, proposal: .init(width: c, height: c)) }
        let autres = subviews.filter { !$0[EstEchiquier.self] }
        let h = Self.hauteurs(autres.map { v in (v.sizeThatFits(.init(width: l, height: 0)).height, v.sizeThatFits(.init(width: l, height: .infinity)).height) }, disponible: b.height - espace * CGFloat(max(0, autres.count - 1)))
        var y = b.minY
        for (v, k) in zip(autres, h) { v.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: .init(width: l, height: k)); y += k + espace }
    }
}

/// Sur un grand écran, le texte garde une largeur confortable à lire.
struct MargeLecture: ViewModifier {
    @State private var marge: CGFloat?
    func body(content: Content) -> some View {
        content.contentMargins(.horizontal, marge, for: .scrollContent)
            .onGeometryChange(for: CGFloat?.self) { $0.size.width > 860 ? ($0.size.width - 800) / 2 : nil } action: { marge = $0 }
    }
}
extension View { func margeLecture() -> some View { modifier(MargeLecture()) } }
