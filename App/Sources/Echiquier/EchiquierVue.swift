import ReglesEchecs
import SwiftUI

struct Fleche: Hashable {
    enum Style: Hashable { case idee, menace, coup, personnelle }
    var depart: Case
    var arrivee: Case
    var style: Style = .idee
    init(_ d: Case, _ a: Case, _ s: Style = .idee) { depart = d; arrivee = a; style = s }
    init(_ c: Coup, _ s: Style = .idee) { self.init(c.depart, c.arrivee, s) }
    var couleur: Color {
        switch style {
        case .idee: Color(hex: 0x0B8A6E)
        case .menace: Color(hex: 0xC8344E)
        case .coup: Color(hex: 0x2F6FB5)
        case .personnelle: Color(hex: 0xE08A00)
        }
    }
}

enum Marque: Hashable {
    /// Cercle : case à regarder.
    case attention
    /// Coche : bonne réponse.
    case juste
    /// Croix : mauvaise réponse.
    case faux
    /// Carré plein discret : case d'un trajet.
    case trajet
}

/// Échiquier interactif : toucher ou glisser, coups légaux, dernier coup, précoup, promotion, flèches.
struct EchiquierVue: View {
    var position: Position
    var orientation: Couleur = .blanc
    var dernierCoup: Coup?
    var fleches: [Fleche] = []
    var marques: [Case: Marque] = [:]
    /// Camps que l'utilisateur peut déplacer.
    var camps: Set<Couleur> = []
    /// Autorise la préparation d'un coup pendant le tour adverse.
    var precoupAutorise = false
    var precoup: Coup?
    /// Pièces masquées (partie à l'aveugle).
    var aveugle = false
    var surCoup: (Coup) -> Void = { _ in }
    var surPrecoup: (Coup?) -> Void = { _ in }
    /// Si défini, chaque touche renvoie la case au lieu de sélectionner une pièce.
    var surCase: ((Case) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var animationsReduites
    @State private var suivi = SuiviPieces(.initiale)
    @State private var selection: Case?
    @State private var glisse: Glisse?
    @State private var promotion: (Case, Case)?
    private var reglages: Reglages { .commun }

    private struct Glisse: Equatable { var depart: Case; var lieu: CGPoint; var etaitSelectionnee: Bool; var bouge = false }

    var body: some View {
        GeometryReader { g in
            let cote = min(g.size.width, g.size.height) / 8
            ZStack(alignment: .topLeading) {
                FondEchiquier(theme: reglages.themeEchiquier, orientation: orientation, coordonnees: reglages.coordonnees)
                surbrillances(cote)
                if !aveugle { piecesVue(cote) }
                FlechesVue(fleches: fleches, orientation: orientation).allowsHitTesting(false)
                marquesVue(cote).allowsHitTesting(false)
                couche(cote)
                if let promotion { choixPromotion(promotion, cote) }
            }
            .frame(width: cote * 8, height: cote * 8)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 6))
        .onAppear { suivi.mettreAJour(position) }
        .onChange(of: position) {
            selection = nil; promotion = nil
            if animationsReduites || reglages.vitesse == .aucune { suivi.mettreAJour(position) }
            else { withAnimation(.snappy(duration: reglages.vitesse.duree)) { suivi.mettreAJour(position) } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Échiquier")
        .accessibilityValue(Text(verbatim: fleches.map { "Flèche de \($0.depart.nom) à \($0.arrivee.nom)" }.joined(separator: ", ")))
    }

    // MARK: Géométrie

    private func centre(_ c: Case, _ cote: CGFloat) -> CGPoint {
        let x = orientation == .blanc ? c.colonne : 7 - c.colonne
        let y = orientation == .blanc ? 7 - c.rangee : c.rangee
        return CGPoint(x: (CGFloat(x) + 0.5) * cote, y: (CGFloat(y) + 0.5) * cote)
    }
    private func caseA(_ p: CGPoint, _ cote: CGFloat) -> Case? {
        let x = Int(floor(p.x / cote)), y = Int(floor(p.y / cote))
        guard (0..<8).contains(x), (0..<8).contains(y) else { return nil }
        return orientation == .blanc ? Case(colonne: x, rangee: 7 - y) : Case(colonne: 7 - x, rangee: y)
    }

    // MARK: Couches

    private func surbrillances(_ cote: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if let d = dernierCoup {
                ForEach([d.depart, d.arrivee], id: \.self) { carre($0, reglages.themeEchiquier.dernierCoup.opacity(0.5), cote) }
            }
            if let p = precoup {
                ForEach([p.depart, p.arrivee], id: \.self) { carre($0, Color(hex: 0x4A5FC1).opacity(0.55), cote) }
            }
            if let s = selection { carre(s, Color(hex: 0x0B8A6E).opacity(0.55), cote) }
            if position.echec, let r = position.roi(position.trait), !aveugle {
                RadialGradient(colors: [.red, .red.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: cote * 0.65)
                    .frame(width: cote, height: cote).position(centre(r, cote))
            }
            if reglages.coupsLegaux, let s = selection {
                ForEach(destinations(s), id: \.self) { a in
                    Group {
                        if position[a] != nil { Circle().strokeBorder(.black.opacity(0.28), lineWidth: cote * 0.09).padding(1) }
                        else { Circle().fill(.black.opacity(0.24)).padding(cote * 0.34) }
                    }
                    .frame(width: cote, height: cote).position(centre(a, cote))
                }
            }
            if let g = glisse, g.bouge, let c = caseA(g.lieu, cote) {
                Rectangle().strokeBorder(.white.opacity(0.9), lineWidth: 3).frame(width: cote, height: cote).position(centre(c, cote))
            }
        }
    }
    private func carre(_ c: Case, _ couleur: Color, _ cote: CGFloat) -> some View {
        Rectangle().fill(couleur).frame(width: cote, height: cote).position(centre(c, cote))
    }

    private func piecesVue(_ cote: CGFloat) -> some View {
        ForEach(suivi.pieces) { a in
            let tenue = glisse?.bouge == true && glisse?.depart == a.place
            Image(reglages.jeuPieces.image(a.piece))
                .resizable().scaledToFit()
                .frame(width: cote * 0.94, height: cote * 0.94)
                .scaleEffect(tenue ? 1.7 : 1)
                .position(tenue ? CGPoint(x: glisse!.lieu.x, y: glisse!.lieu.y - cote * 0.6) : centre(a.place, cote))
                .zIndex(tenue ? 2 : a.place == dernierCoup?.arrivee ? 1 : 0)
                .transition(.opacity)
                .accessibilityHidden(true)
        }
    }

    private func marquesVue(_ cote: CGFloat) -> some View {
        ForEach(marques.sorted { $0.key < $1.key }, id: \.key) { c, m in
            Group {
                switch m {
                case .attention: Circle().strokeBorder(Color(hex: 0xE08A00), lineWidth: cote * 0.08)
                case .trajet: RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0x0B8A6E).opacity(0.4)).padding(cote * 0.12)
                case .juste, .faux:
                    Image(systemName: m == .juste ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .resizable().symbolRenderingMode(.palette)
                        .foregroundStyle(.white, m == .juste ? Color(hex: 0x2E7D32) : Color(hex: 0xB3324A))
                        .frame(width: cote * 0.42, height: cote * 0.42)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
            .frame(width: cote, height: cote).position(centre(c, cote))
        }
        .accessibilityHidden(true)
    }

    /// Couche tactile, et une case accessible par élément pour VoiceOver.
    private func couche(_ cote: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect).gesture(geste(cote)).accessibilityHidden(true)
            ForEach(Case.toutes.sorted { ($0.rangee, $1.colonne) > ($1.rangee, $0.colonne) }, id: \.self) { c in
                Color.clear.frame(width: cote, height: cote).position(centre(c, cote)).allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel(descriptionVocale(c))
                    .accessibilityIdentifier("case-\(c.nom)")
                    .accessibilityAddTraits(selection == c ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { toucher(c) }
            }
        }
    }
    private func descriptionVocale(_ c: Case) -> Text {
        var s = c.nom
        // À l'aveugle, VoiceOver ne révèle pas non plus les pièces.
        if !aveugle { s += ", " + (position[c]?.nomComplet ?? "vide") }
        if let sel = selection, destinations(sel).contains(c) { s += ", destination possible" }
        if dernierCoup?.arrivee == c { s += ", dernier coup" }
        switch marques[c] {
        case .juste: s += ", correct"
        case .faux: s += ", incorrect"
        case .attention: s += ", case signalée"
        default: break
        }
        return Text(verbatim: s)
    }

    private func choixPromotion(_ p: (Case, Case), _ cote: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.45)).onTapGesture { promotion = nil }
            HStack(spacing: 6) {
                ForEach([TypePiece.dame, .tour, .fou, .cavalier], id: \.self) { t in
                    Button {
                        promotion = nil
                        envoyer(Coup(p.0, p.1, promotion: t))
                    } label: {
                        Image(reglages.jeuPieces.image(Piece(t, position[p.0]?.couleur ?? .blanc)))
                            .resizable().scaledToFit().padding(6)
                            .frame(width: cote * 1.5, height: cote * 1.5)
                            .background(Color(hex: 0xF3EEE2), in: .rect(cornerRadius: 12))
                    }
                    .accessibilityLabel(Text("Promouvoir en \(t.nom)"))
                }
            }
        }
        .transition(.opacity)
    }

    // MARK: Interaction

    private func peutBouger(_ c: Case) -> Bool {
        guard let p = position[c] else { return false }
        return camps.contains(p.couleur) && (p.couleur == position.trait || precoupAutorise)
    }
    private func estPrecoup(_ c: Case) -> Bool { position[c].map { $0.couleur != position.trait } ?? false }

    private func destinations(_ d: Case) -> [Case] {
        guard let p = position[d] else { return [] }
        if p.couleur == position.trait { return Array(Set(position.coupsLegaux(depuis: d).map(\.arrivee))) }
        // Précoup : toutes les cases que la pièce pourrait atteindre une fois l'adversaire passé.
        var m = Attaques.piece(p.type, p.couleur, d, 0)
        if p.type == .pion {
            let s = p.couleur == .blanc ? 1 : -1
            if let a = d.decalee(colonnes: 0, rangees: s) { m |= a.bit }
            if d.rangee == (p.couleur == .blanc ? 1 : 6), let a = d.decalee(colonnes: 0, rangees: 2 * s) { m |= a.bit }
        }
        if p.type == .roi {
            if position.roques.contains(p.couleur == .blanc ? .petitBlanc : .petitNoir) { m |= Case(d.index + 2).bit }
            if position.roques.contains(p.couleur == .blanc ? .grandBlanc : .grandNoir) { m |= Case(d.index - 2).bit }
        }
        return Array(Cases64(m))
    }

    private func toucher(_ c: Case) {
        if let surCase { surCase(c); return }
        if let s = selection, s != c, destinations(s).contains(c) { tenter(s, c); return }
        if peutBouger(c), selection != c { selection = c } else { selection = nil; surPrecoup(nil) }
    }
    private func tenter(_ d: Case, _ a: Case) {
        selection = nil
        guard destinations(d).contains(a) else { return }
        if position.demandePromotion(d, a) {
            if estPrecoup(d) { envoyer(Coup(d, a, promotion: .dame)) } else { promotion = (d, a) }
        } else { envoyer(Coup(d, a)) }
    }
    private func envoyer(_ c: Coup) {
        if estPrecoup(c.depart) { surPrecoup(c) } else { surCoup(c) }
    }

    private func geste(_ cote: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in
                if glisse == nil {
                    guard let c = caseA(v.startLocation, cote) else { return }
                    if surCase == nil, peutBouger(c), !(selection.map { destinations($0).contains(c) } ?? false) {
                        glisse = Glisse(depart: c, lieu: v.location, etaitSelectionnee: selection == c)
                        selection = c
                    }
                    return
                }
                glisse?.lieu = v.location
                if hypot(v.translation.width, v.translation.height) > 8 { glisse?.bouge = true }
            }
            .onEnded { v in
                defer { glisse = nil }
                guard let c = caseA(v.location, cote) else { return }
                guard let g = glisse else { toucher(c); return }
                if g.bouge, c != g.depart { tenter(g.depart, c) }
                else if g.etaitSelectionnee, !g.bouge { selection = nil; surPrecoup(nil) }
            }
    }
}

extension View {
    /// Échiquier d'un écran : presque toute la largeur, servi avant les textes défilants qui l'entourent.
    func cadreEchiquier() -> some View { padding(.horizontal, 4).layoutPriority(1).layoutValue(key: EstEchiquier.self, value: true) }
}

/// Cases et coordonnées, dessinées une seule fois.
struct FondEchiquier: View, Equatable {
    private let claire: Color, foncee: Color
    var orientation: Couleur
    var coordonnees: Bool
    init(theme: ThemeEchiquier, orientation: Couleur, coordonnees: Bool) {
        // Couleurs lues ici : changer « Mes couleurs » redessine l'échiquier.
        claire = theme.claire; foncee = theme.foncee; self.orientation = orientation; self.coordonnees = coordonnees
    }
    var body: some View {
        Canvas { ctx, taille in
            let k = taille.width / 8
            for y in 0..<8 {
                for x in 0..<8 {
                    let clair = (x + y) % 2 == 0
                    let r = CGRect(x: CGFloat(x) * k, y: CGFloat(y) * k, width: k + 0.5, height: k + 0.5)
                    ctx.fill(Path(r), with: .color(clair ? claire : foncee))
                    guard coordonnees else { continue }
                    let teinte = clair ? foncee : claire
                    let police = Font.system(size: k * 0.2, weight: .bold, design: .rounded)
                    if x == 0 {
                        let n = orientation == .blanc ? 8 - y : y + 1
                        ctx.draw(Text(verbatim: "\(n)").font(police).foregroundStyle(teinte), at: CGPoint(x: k * 0.1, y: r.minY + k * 0.14))
                    }
                    if y == 7 {
                        let l = Case(orientation == .blanc ? x : 7 - x).lettreColonne
                        ctx.draw(Text(verbatim: l).font(police).foregroundStyle(teinte), at: CGPoint(x: r.maxX - k * 0.12, y: r.maxY - k * 0.14))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct FlechesVue: View {
    var fleches: [Fleche]
    var orientation: Couleur
    var body: some View {
        Canvas { ctx, taille in
            let k = taille.width / 8
            func centre(_ c: Case) -> CGPoint {
                let x = orientation == .blanc ? c.colonne : 7 - c.colonne, y = orientation == .blanc ? 7 - c.rangee : c.rangee
                return CGPoint(x: (CGFloat(x) + 0.5) * k, y: (CGFloat(y) + 0.5) * k)
            }
            for f in fleches where f.depart != f.arrivee {
                let a = centre(f.depart), b = centre(f.arrivee)
                let angle = atan2(b.y - a.y, b.x - a.x), tete = k * 0.42
                let bout = CGPoint(x: b.x - cos(angle) * k * 0.08, y: b.y - sin(angle) * k * 0.08)
                let base = CGPoint(x: bout.x - cos(angle) * tete * 0.85, y: bout.y - sin(angle) * tete * 0.85)
                let depart = CGPoint(x: a.x + cos(angle) * k * 0.3, y: a.y + sin(angle) * k * 0.3)
                var corps = Path(); corps.move(to: depart); corps.addLine(to: base)
                var pointe = Path()
                pointe.move(to: bout)
                for s in [-1.0, 1.0] {
                    pointe.addLine(to: CGPoint(x: bout.x - cos(angle + s * 0.52) * tete, y: bout.y - sin(angle + s * 0.52) * tete))
                }
                pointe.closeSubpath()
                var couche = ctx
                couche.opacity = 0.82
                couche.drawLayer { c in
                    c.stroke(corps, with: .color(f.couleur), style: StrokeStyle(lineWidth: k * 0.16, lineCap: .round))
                    c.fill(pointe, with: .color(f.couleur))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
