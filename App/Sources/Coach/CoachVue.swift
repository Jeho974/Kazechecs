import Coach
import Moteurs
import ReglesEchecs
import SwiftUI

extension NiveauExplication {
    /// Niveau choisi, ou niveau conseillé selon l'avancée dans le parcours.
    static var courant: NiveauExplication {
        get { Reglages.commun.niveauExplication ?? (Profil.commun.d.niveauOuvert <= 2 ? .debutant : Profil.commun.d.niveauOuvert <= 4 ? .intermediaire : .avance) }
        set { Reglages.commun.niveauExplication = newValue }
    }
}

extension ReponseCoach {
    /// Position à montrer, avec ses flèches et ses cases.
    func position(_ a: CoupAnalyse) -> Position {
        switch vue {
        case .avant: a.position
        case .apres: a.position.apres(a.coup)
        case .apresMeilleur: a.meilleure.first.map { a.position.apres($0) } ?? a.position
        }
    }
    var flechesVue: [Fleche] { fleches.map { Fleche($0, question == .meilleur ? .idee : .menace) } }
    var marques: [Case: Marque] { Dictionary(cases.map { ($0, question == .fonctionne ? Marque.juste : .attention) }) { a, _ in a } }
}

/// Explication d'une faute, à trois niveaux. Toucher une question montre la réponse sur l'échiquier.
struct CoachVue: View {
    var analyse: CoupAnalyse
    var reconnues: [ErreurReconnue]
    @Binding var choix: ReponseCoach?
    var body: some View {
        let l = Explicateur.repondre(analyse, niveau: .courant, erreurs: reconnues, style: Reglages.commun.notation)
        VStack(alignment: .leading, spacing: 10) {
            Picker("Niveau d'explication", selection: .init(get: { NiveauExplication.courant }, set: { NiveauExplication.courant = $0; choix = nil })) {
                ForEach(NiveauExplication.allCases) { Text(verbatim: $0.nom).tag($0) }
            }.pickerStyle(.segmented).accessibilityIdentifier("niveau-explication")
            if !reconnues.isEmpty { Enroulement { ForEach(reconnues, id: \.self) { Pastille(texte: "\($0.faiblesse.nom)", couleur: Palette.letchi) } } }
            ForEach(l) { r in question(r) }
            comparaison
            Text("Touche une question pour voir la réponse sur l'échiquier.").font(.caption).foregroundStyle(Palette.encreDouce)
        }
    }
    private func question(_ r: ReponseCoach) -> some View {
        let actif = choix == r
        return Button { withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .snappy) { choix = actif ? nil : r } } label: {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: r.question.texte).font(.caption.bold()).foregroundStyle(actif ? Palette.lagon : Palette.encreDouce)
                    Text(verbatim: r.texte).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: actif ? "eye.fill" : "eye").font(.footnote).foregroundStyle(actif ? Palette.lagon : Palette.encreDouce).accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading).padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.lagon.opacity(actif ? 0.12 : 0.05), in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(actif ? Palette.lagon : .clear, lineWidth: 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityIdentifier("coach-\(r.question.rawValue)").accessibilityAddTraits(actif ? .isSelected : [])
        .accessibilityHint("Montre sur l'échiquier")
    }
    /// Les deux positions côte à côte : après le coup joué, après le meilleur coup.
    @ViewBuilder private var comparaison: some View {
        if let b = analyse.meilleure.first, b != analyse.coup, analyse.position.estLegal(b) {
            HStack(alignment: .top, spacing: 12) {
                vignette(analyse.coup, analyse.apres, "Ton coup", Palette.letchi)
                vignette(b, analyse.avant, "Le meilleur", Palette.fougere)
            }
        }
    }
    private func vignette(_ c: Coup, _ e: Evaluation, _ t: LocalizedStringKey, _ couleur: Color) -> some View {
        let p = analyse.position
        return VStack(spacing: 4) {
            MiniEchiquier(position: p.apres(c), orientation: p.trait).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(couleur, lineWidth: 2) }
            Text(t).font(.caption.bold()).foregroundStyle(couleur)
            Text(verbatim: "\(noter(c, dans: p)) · \(e.pourBlancs(trait: p.trait).texte)").font(.caption.monospacedDigit()).foregroundStyle(Palette.encre)
        }.frame(maxWidth: 150).frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}
