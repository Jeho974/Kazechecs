import Coach
import Contenus
import ReglesEchecs
import SwiftUI

/// « Mon Coach » : l'échiquier, la conversation et les questions proposées.
struct MonCoachVue: View {
    @State private var s: SessionCoach
    @State private var texte = ""
    @State private var retourne = false
    @State private var petit = false
    @State private var ajoutees: Set<UUID> = []
    @State private var reformuler = Reformulation.voulue
    @State private var garder = HistoriqueCoach.actif
    @State private var anciennes = HistoriqueCoach.lire()
    @FocusState private var saisie: Bool
    @Environment(Navigateur.self) private var nav
    init(_ c: CibleCoach) { _s = State(initialValue: SessionCoach(c)) }

    private var orientation: Couleur { let c = s.camp ?? .blanc; return retourne ? c.adverse : c }
    var body: some View {
        EcranEchiquier(espace: 8) {
            EchiquierVue(position: s.position, orientation: orientation, dernierCoup: s.dernier, fleches: fleches, marques: marques, camps: s.enCours ? [] : [s.position.trait], surCoup: { s.jouer($0) })
                // Le clavier ou un petit écran : l'échiquier laisse la place à la conversation.
                .frame(maxWidth: saisie ? 200 : petit ? 280 : .infinity).cadreEchiquier()
            if s.longueur > 0 { Navigation(indice: .init(get: { s.rang }, set: { s.avancer(a: $0) }), total: s.longueur) }
            conversation
            questions
            champ
        }
        .onGeometryChange(for: Bool.self) { $0.size.height < 620 && $0.size.width < 500 } action: { if !saisie { petit = $0 } }
        .fondIle().compterLeTemps()
        .navigationTitle("Mon Coach").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
        .toolbar {
            Menu {
                Picker("Niveau d'explication", selection: .init(get: { NiveauExplication.courant }, set: { NiveauExplication.courant = $0 })) { ForEach(NiveauExplication.allCases) { Text(verbatim: $0.nom).tag($0) } }
                Button("Retourner l'échiquier", systemImage: "arrow.up.arrow.down") { retourne.toggle() }
                if Reformulation.disponible { Toggle("Reformuler avec Apple Intelligence", systemImage: "text.quote", isOn: $reformuler) }
                Toggle("Garder l'historique sur cet iPhone", systemImage: "clock.arrow.circlepath", isOn: $garder)
                Button("Effacer la conversation", systemImage: "trash", role: .destructive) { s.effacer(); HistoriqueCoach.effacer(); anciennes = [] }.disabled(s.messages.isEmpty && anciennes.isEmpty)
            } label: { Label("Options", systemImage: "ellipsis.circle") }
        }
        .onChange(of: reformuler) { Reformulation.voulue = reformuler }
        .onChange(of: garder) { HistoriqueCoach.actif = garder; if !garder { anciennes = [] } }
        .task { await SuiviJoueur.commun.actualiser() }
        .onDisappear { s.arreter() }
    }

    private var conversation: some View {
        ScrollViewReader { d in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !anciennes.isEmpty {
                        DisclosureGroup("Questions précédentes") {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(anciennes.reversed()) { e in
                                    Button { saisie = false; s.montrer(e.reponse, rang: 0) } label: {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(verbatim: e.question).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.encre)
                                            Text(verbatim: e.reponse.texte).font(.footnote).foregroundStyle(Palette.encreDouce)
                                        }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                                    }.buttonStyle(.plain)
                                }
                            }.padding(.top, 8)
                        }.padding(12).background(Palette.carte, in: .rect(cornerRadius: 14)).accessibilityIdentifier("historique-coach")
                    }
                    if s.messages.isEmpty {
                        Bulle(texte: Text("Pose une question sur la position, un coup ou tes progrès. Mes réponses viennent de Stockfish, des règles et de tes parties : quand je ne sais pas, je le dis."))
                    }
                    ForEach(s.messages) { m in message(m).id(m.id) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: s.messages.last?.reponse) { if let m = s.messages.last { withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .snappy) { d.scrollTo(m.id, anchor: .top) } } }
        }
    }
    /// Flèches et cases de la réponse, tant que sa variante n'est pas déroulée.
    private var fleches: [Fleche] { s.rang == 0 ? (s.montre?.fleches ?? []).map { Fleche($0) } : [] }
    private var marques: [Case: Marque] {
        var m: [Case: Marque] = [:]
        if s.rang == 0 { for c in s.montre?.cases ?? [] { m[c] = .attention } }
        return m
    }
    private func message(_ m: SessionCoach.Message) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: m.question).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.surLagon).padding(.horizontal, 12).padding(.vertical, 8)
                .background(Palette.lagon, in: .rect(cornerRadius: 14)).frame(maxWidth: .infinity, alignment: .trailing)
            if let r = m.reponse {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: m.reformule ?? r.texte).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("reponse-coach")
                    if m.developpe {
                        if m.reformule != nil { Text(verbatim: r.texte).font(.subheadline).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true) }
                        if let d = r.detail, !d.isEmpty { Text(verbatim: d).font(.subheadline).foregroundStyle(Palette.encre).fixedSize(horizontal: false, vertical: true) }
                    }
                    Text(verbatim: m.reformule == nil ? r.source.nom : "\(r.source.nom) · \(String(localized: "reformulé par Apple Intelligence"))").font(.caption).foregroundStyle(Palette.encreDouce)
                    actions(m, r)
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.carte, in: .rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(r.source == .limite ? Palette.curcuma : Palette.trait) }
            } else { ProgressView("Je vérifie…").padding(.vertical, 6) }
        }
    }
    private func actions(_ m: SessionCoach.Message, _ r: ReponseConversation) -> some View {
        Enroulement {
            if r.detail?.isEmpty == false || m.reformule != nil { bouton(m.developpe ? "Moins" : "En détail", "text.alignleft", "detail-coach") { s.developper(m) } }
            if !r.variante.isEmpty { bouton("Montre-moi", "play", "montre-coach") { saisie = false; s.montrer(r, rang: s.montre == r ? s.rang + 1 : 1) } }
            ForEach(r.actions, id: \.self) { a in
                switch a {
                case .pratiquer(let t): if ThemesPuzzles.noms[t] != nil { bouton("Fais-moi pratiquer", "puzzlepiece", "pratique-coach") { nav.ouvrir(.session(.theme(t))) } }
                case .finales: bouton("Finales", "flag.checkered") { nav.ouvrir(.finales) }
                case .seance: bouton("Ma séance", "figure.run") { nav.onglet = .accueil }
                case .profil: bouton("Mon profil", "person.crop.square") { nav.ouvrir(.profil) }
                case .ouvertures: bouton("Ouvertures", "book") { nav.ouvrir(.ouvertures) }
                case .reviser(let c): bouton(ajoutees.contains(m.id) ? "Dans mes révisions" : "Ajouter à mes révisions", ajoutees.contains(m.id) ? "checkmark" : "plus", "revise-coach") { _ = SessionCoach.reviser(r, c); ajoutees.insert(m.id) }.disabled(ajoutees.contains(m.id))
                }
            }
        }
    }
    private func bouton(_ t: LocalizedStringKey, _ i: String, _ id: String = "", _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: i).font(.footnote.weight(.semibold)) }.buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier(id)
    }

    private var questions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if s.estAilleurs { Button("Revenir à la position", systemImage: "arrow.uturn.backward") { s.revenir() }.buttonStyle(.borderedProminent).accessibilityIdentifier("revenir-coach") }
                ForEach(s.suggestions, id: \.self) { q in Button { saisie = false; s.demander(q) } label: { Text(verbatim: q) }.buttonStyle(.bordered).disabled(s.enCours).accessibilityIdentifier("question") }
            }.font(.footnote).padding(.horizontal, 12)
        }.frame(height: 40)
    }
    private var champ: some View {
        HStack(spacing: 8) {
            TextField("Ta question", text: $texte).textFieldStyle(.roundedBorder).focused($saisie).submitLabel(.send).onSubmit(envoyer).accessibilityIdentifier("champ-coach")
            Button("Envoyer", systemImage: "arrow.up.circle.fill", action: envoyer).labelStyle(.iconOnly).font(.title2).frame(minWidth: 44, minHeight: 44).disabled(s.enCours || texte.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("envoyer-coach")
        }.padding(.horizontal, 12).padding(.bottom, 4)
    }
    private func envoyer() { s.demander(texte); texte = ""; saisie = false }
}
