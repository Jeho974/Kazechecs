import Coach
import Moteurs
import Progression
import ReglesEchecs
import SwiftUI

/// Écran de jeu.
struct PartieVue: View {
    @State var session: SessionPartie
    /// Nouvelle partie avec les mêmes réglages.
    var rejouer: (SessionPartie.Config) -> Void
    @Environment(\.dismiss) private var fermer
    @Environment(\.scenePhase) private var phase
    @State private var confirmation: Confirmation?
    @State private var bilan: PartieJouee?
    @State private var finMasquee = false
    @State private var retourne = false
    @State private var devoile = false

    private enum Confirmation: Identifiable { case abandon, nulle; var id: Self { self } }
    private var orientation: Couleur { retourne ? session.orientation.adverse : session.orientation }

    var body: some View {
        VStack(spacing: 8) {
            joueur(orientation.adverse)
            EchiquierVue(position: session.alerte.map { session.partie.position.apres($0.coup) } ?? session.position, orientation: orientation, dernierCoup: session.alerte?.coup ?? session.dernierCoup,
                         fleches: session.enDirect ? session.flecheIndice.map { [Fleche($0)] } ?? [] : [], camps: session.camps,
                         precoupAutorise: !session.aDeux && !session.config.coach, precoup: session.precoup, aveugle: session.config.aveugle && !devoile && session.fin == nil,
                         surCoup: { session.jouer($0) }, surPrecoup: { session.precoup = $0 })
                .cadreEchiquier()
            joueur(orientation)
            RubanCoups(partie: session.partie, indice: session.vu ?? session.partie.coups.count) { n in session.vu = n == session.partie.coups.count ? nil : n }
            ScrollView { messages.padding(.horizontal, 12) }.scrollBounceBehavior(.basedOnSize)
            Spacer(minLength: 0)
            actions
        }
        .fondIle()
        .navigationTitle(session.adversaire?.nom ?? String(localized: "Partie à deux"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { session.activer(); UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; if session.fin == nil { session.suspendre() } }
        .onChange(of: phase) { _, p in
            if p == .active { session.activer() } else if p == .background { session.suspendre() }
        }
        .confirmationDialog(confirmation == .abandon ? "Abandonner la partie ?" : "Proposer la nulle ?", isPresented: .init(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }), titleVisibility: .visible, presenting: confirmation) { c in
            switch c {
            case .abandon: Button("Abandonner", role: .destructive) { session.abandonner() }
            case .nulle: Button(session.aDeux ? "Nulle d'un commun accord" : "Proposer la nulle") { session.proposerNulle() }
            }
            Button("Continuer à jouer", role: .cancel) {}
        }
        .navigationDestination(item: $bilan) { BilanVue(jouee: $0) }
    }

    // MARK: Joueurs

    private func joueur(_ c: Couleur) -> some View {
        HStack(spacing: 10) {
            if let a = session.adversaire, c != session.config.camp { Portrait(symbole: a.symbole, niveau: a.niveau, taille: 38) }
            else { Portrait(symbole: c == .blanc ? "circle" : "circle.fill", niveau: 1400, taille: 38) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: session.nom(c)).font(.headline).foregroundStyle(Palette.encre)
                    if let a = session.adversaire, c != session.config.camp, session.config.niveauStockfish == nil { Text(verbatim: "\(a.niveau)").font(.subheadline).foregroundStyle(Palette.encreDouce) }
                    if session.reflechit, c != session.config.camp { ProgressView().controlSize(.small).accessibilityLabel("Réfléchit") }
                }
                Captures(position: session.position, depart: session.partie.depart, camp: c)
            }
            Spacer()
            if session.pendule != nil { penduleVue(c) }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 46)
    }
    private func penduleVue(_ c: Couleur) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            let p = session.pendule!, s = p.restant(c), actif = p.actif == c
            Text(verbatim: Pendule.texte(s)).font(.title2.weight(.semibold).monospacedDigit())
                .foregroundStyle(s < 10 && actif ? Color.white : actif ? Palette.surLagon : Palette.encre)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(s < 10 && actif ? Color(hex: 0xB3324A) : actif ? Palette.lagon : Palette.carte, in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.trait) }
                .accessibilityLabel("Temps restant, \(c.nom)")
                .accessibilityValue(Text(verbatim: Duration.seconds(Int(s)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))))
        }
    }

    // MARK: Messages

    @ViewBuilder private var messages: some View {
        VStack(spacing: 8) {
            if let f = session.fin, !finMasquee { resultat(f) }
            if let a = session.alerte {
                Bulle(texte: Text(verbatim: "\(a.titre). \(a.texte)"), ton: .attention)
                HStack {
                    Button("Reprendre mon coup") { session.reflechir() }.buttonStyle(.principal)
                    Button("Jouer quand même") { session.confirmer(a) }.buttonStyle(.secondaire)
                }
            }
            if let e = session.erreur {
                Bulle(texte: Text(verbatim: e), ton: .faux)
                Button("Réessayer") { session.reessayer() }.buttonStyle(.secondaire)
            }
            if session.sauvegardeEnEchec { Bulle(texte: Text("Cette partie n'a pas pu être sauvegardée. Vérifie l'espace libre de ton iPhone."), ton: .attention) }
            if let i = session.indice { Bulle(texte: Text(verbatim: i)) }
            if let m = session.message { Bulle(texte: Text(verbatim: m)) }
            if let r = session.nulleReclamable {
                Button("Réclamer la nulle (\(r.texte))") { session.reclamerNulle() }.buttonStyle(.secondaire)
            }
            Text(statut).font(.subheadline).foregroundStyle(Palette.encreDouce).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("statut")
            if let o = session.ouverture {
                Text(verbatim: "\(o.eco) · \(o.nom)").font(.footnote).foregroundStyle(Palette.encreDouce).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    private var statut: LocalizedStringKey {
        if let f = session.fin { return "Partie terminée : \(f.raison.texte)." }
        if !session.enDirect { return "Tu regardes une position passée." }
        if session.verifie { return session.config.coach ? "Le coach regarde…" : "Ta proposition est étudiée…" }
        if session.aDeux { return session.partie.position.trait == .blanc ? "Aux Blancs de jouer." : "Aux Noirs de jouer." }
        return session.auJoueur ? "À toi de jouer." : "\(session.adversaire?.nom ?? "") réfléchit…"
    }

    private func resultat(_ f: FinDePartie) -> some View {
        Carte {
            HStack(alignment: .firstTextBaseline) {
                Text(titreFin(f)).font(.title2.bold()).fontDesign(.serif).foregroundStyle(Palette.encre).accessibilityIdentifier("resultat")
                Spacer()
                Text(verbatim: f.resultat == .nulle ? "½ – ½" : f.resultat == .blancs ? "1 – 0" : "0 – 1").font(.title3.monospacedDigit()).foregroundStyle(Palette.encreDouce)
            }
            Text(verbatim: f.raison.texte.prefix(1).uppercased() + f.raison.texte.dropFirst() + ".").foregroundStyle(Palette.encreDouce)
            Label(session.nature.compte ? "Partie classée" : "\(session.nature.explication)", systemImage: session.nature.compte ? "chart.line.uptrend.xyaxis" : "info.circle")
                .font(.footnote).foregroundStyle(Palette.encreDouce).accessibilityIdentifier("nature")
            if let p = session.partieEnregistree { Button("Analyser la partie") { bilan = p }.buttonStyle(.principal) }
            Button("Rejouer") {
                var c = session.config
                if !session.aDeux, c.fen == nil { c.camp = c.camp.adverse }
                rejouer(c)
            }.buttonStyle(.secondaire)
        }
    }
    private func titreFin(_ f: FinDePartie) -> LocalizedStringKey {
        guard let v = f.resultat.vainqueur else { return "Partie nulle" }
        if session.aDeux { return v == .blanc ? "Les Blancs gagnent" : "Les Noirs gagnent" }
        return v == session.config.camp ? "Victoire !" : "Défaite"
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: 0) {
            action("arrow.up.arrow.down", "Retourner") { retourne.toggle() }
            action("chevron.left", "Précédent", (session.vu ?? session.partie.coups.count) > 0) { session.vu = (session.vu ?? session.partie.coups.count) - 1 }
            action("chevron.right", "Suivant", session.vu != nil) {
                let n = (session.vu ?? 0) + 1
                session.vu = n >= session.partie.coups.count ? nil : n
            }
            if session.config.coach, session.fin == nil {
                action("lightbulb", session.palier == nil ? "Indice" : session.palier == .coup ? "Indice" : "Plus précis", session.auJoueur && session.enDirect && !session.verifie && session.alerte == nil) { session.demanderIndice() }
                action("arrow.uturn.backward", "Reprendre", session.peutReprendre && session.alerte == nil) { session.reprendre() }
            }
            if session.config.aveugle, session.fin == nil { action(devoile ? "eye.slash" : "eye", devoile ? "Masquer" : "Montrer") { devoile.toggle() } }
            if session.fin == nil {
                Menu {
                    Button("Proposer la nulle", systemImage: "equal.circle") { confirmation = .nulle }.disabled(!session.auJoueur)
                    Button("Abandonner", systemImage: "flag", role: .destructive) { confirmation = .abandon }
                } label: { etiquette("ellipsis.circle", "Options") }
            }
        }
        .padding(.vertical, 4)
        .background(Palette.carte.ignoresSafeArea())
        .overlay(alignment: .top) { Divider() }
    }
    private func etiquette(_ s: String, _ t: LocalizedStringKey) -> some View {
        VStack(spacing: 3) {
            Image(systemName: s).font(.title3).frame(height: 24)
            Text(t).font(.caption2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect)
        // Cinq commandes sur une ligne : au-delà, l'appui long affiche le libellé en grand.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge).accessibilityShowsLargeContentViewer { Label(t, systemImage: s) }
    }
    private func action(_ s: String, _ t: LocalizedStringKey, _ actif: Bool = true, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { etiquette(s, t) }.disabled(!actif)
    }
}
