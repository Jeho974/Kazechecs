import Progression
import SwiftUI
import UserNotifications

/// Rappels locaux, facultatifs et programmés sur l'iPhone. Aucune notification distante.
@MainActor enum Rappels {
    static func reglage(_ t: TypeRappel) -> ReglageRappel { Profil.commun.d.rappels[t.rawValue] ?? .parDefaut(t) }

    /// Enregistre un réglage. Renvoie `false` si l'utilisateur a refusé les notifications.
    static func regler(_ t: TypeRappel, _ r: ReglageRappel) async -> Bool {
        var r = r, accord = true
        if r.actif { accord = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true }
        if !accord { r.actif = false }
        Profil.commun.d.rappels[t.rawValue] = r
        await actualiser()
        return accord
    }

    private static var tour = 0
    /// Refait tous les rappels d'après l'état du moment : un rappel ne doit jamais annoncer ce qui est déjà fait.
    static func actualiser(_ maintenant: Date = .now) async {
        guard !Essais.actifs else { return }
        tour += 1
        let ici = tour, c = UNUserNotificationCenter.current(), l = prevus(maintenant)
        c.removeAllPendingNotificationRequests()
        for r in l {
            // Un réglage plus récent a déjà tout refait.
            guard ici == tour else { return }
            try? await c.add(UNNotificationRequest(identifier: r.id, content: contenu(r), trigger: UNCalendarNotificationTrigger(dateMatching: r.composants, repeats: false)))
        }
    }
    static func prevus(_ maintenant: Date = .now) -> [RappelPrevu] {
        let d = Profil.commun.d, m = Magasin.commun, j = m.jours[maintenant.numeroDeJour]
        let r = Dictionary(uniqueKeysWithValues: TypeRappel.allCases.compactMap { t in d.rappels[t.rawValue].map { (t, $0) } })
        guard r.values.contains(where: \.actif) else { return [] }
        let etat = EtatRappels(echeances: m.cartes.values.map(\.suivi.echeance), puzzleFait: d.dernierPuzzleDuJour == maintenant.numeroDeJour, objectif: d.objectifPuzzles, faits: j?.puzzles ?? 0,
                               actifAujourdhui: j.map { $0.puzzles + $0.lecons + $0.parties > 0 } ?? false)
        return PlanRappels.prevoir(r, etat: etat, maintenant: maintenant, calendrier: .current)
    }
    static func texte(_ r: RappelPrevu) -> (titre: String, corps: String) {
        let n = r.nombre ?? 0
        return switch r.type {
        case .entrainement: (String(localized: "Ta séance d'échecs"), String(localized: "Dix minutes suffisent pour garder le rythme."))
        case .puzzle: (String(localized: "Puzzle du jour"), String(localized: "Une nouvelle position t'attend."))
        case .revisions: (String(localized: "Tes révisions"), String(localized: "\(n) éléments à revoir."))
        case .objectif: (String(localized: "Ton objectif du jour"), String(localized: "Encore \(n) puzzles pour l'atteindre."))
        case .rapport: (String(localized: "Ton rapport de la semaine"), String(localized: "Le bilan de la semaine écoulée est prêt."))
        }
    }
    private static func contenu(_ r: RappelPrevu) -> UNNotificationContent {
        let n = UNMutableNotificationContent(), t = texte(r)
        n.title = t.titre; n.body = t.corps; n.sound = .default; n.threadIdentifier = r.type.rawValue
        return n
    }
    /// Écran ouvert quand la notification est touchée.
    static func ouvrir(_ identifiant: String) {
        let nav = Navigateur.commun
        switch identifiant.split(separator: "-").dropFirst().first.flatMap({ TypeRappel(rawValue: String($0)) }) {
        case .puzzle: nav.ouvrir(.session(.jour))
        case .objectif: nav.ouvrir(.session(.adaptatif))
        case .entrainement, .revisions, .rapport, nil: nav.onglet = .accueil
        }
    }
}

nonisolated final class DelegueRappels: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let commun = DelegueRappels()
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        Task { @MainActor in Rappels.ouvrir(id) }
        completionHandler()
    }
}

extension TypeRappel {
    var nom: LocalizedStringKey {
        switch self { case .entrainement: "Entraînement"; case .puzzle: "Puzzle du jour"; case .revisions: "Révisions à faire"; case .objectif: "Objectif quotidien"; case .rapport: "Rapport de la semaine" }
    }
    var detail: LocalizedStringKey {
        switch self {
        case .entrainement: "Les jours où tu n'as encore rien fait."
        case .puzzle: "S'il n'est pas déjà résolu."
        case .revisions: "Seulement si quelque chose est à revoir."
        case .objectif: "S'il te reste des puzzles à faire."
        case .rapport: "Le bilan de la semaine écoulée."
        }
    }
}

struct RappelsVue: View {
    @State private var refus = false
    var body: some View {
        Form {
            ForEach(TypeRappel.allCases) { t in section(t) }
            Section {} footer: { Text("Les rappels sont préparés sur ton iPhone, à l'heure locale. Si tu n'ouvres pas l'app pendant douze jours, ils s'arrêtent d'eux-mêmes.") }
        }
        .scrollContentBackground(.hidden).fondIle()
        .navigationTitle("Rappels").navigationBarTitleDisplayMode(.inline)
        .alert("Notifications refusées", isPresented: $refus) { Button("OK") {} } message: { Text("Autorise-les dans Réglages › Notifications › KazÉchecs.") }
    }
    private func modifier(_ t: TypeRappel, _ f: (inout ReglageRappel) -> Void) {
        var r = Rappels.reglage(t); f(&r)
        // Affiché tout de suite, puis confirmé par iOS.
        Profil.commun.d.rappels[t.rawValue] = r
        Task { if await !Rappels.regler(t, r) { refus = true } }
    }
    private func section(_ t: TypeRappel) -> some View {
        let r = Rappels.reglage(t)
        return Section {
            Toggle(t.nom, isOn: .init(get: { r.actif }, set: { v in modifier(t) { $0.actif = v } })).accessibilityIdentifier("rappel-\(t.rawValue)")
            if r.actif {
                DatePicker("Heure", selection: .init(get: { Calendar.current.date(from: DateComponents(hour: r.heure, minute: r.minute)) ?? .now },
                                                     set: { d in let c = Calendar.current.dateComponents([.hour, .minute], from: d); modifier(t) { $0.heure = c.hour ?? 18; $0.minute = c.minute ?? 0 } }), displayedComponents: .hourAndMinute)
                jours(t, r)
            }
        } footer: { Text(t.detail) }
    }
    private func jours(_ t: TypeRappel, _ r: ReglageRappel) -> some View {
        HStack(spacing: 4) {
            ForEach(1...7, id: \.self) { j in
                let choisi = r.jours.contains(j), nom = Calendar(identifier: .gregorian).francais.standaloneWeekdaySymbols[j % 7]
                Button { modifier(t) { if choisi { if $0.jours.count > 1 { $0.jours.remove(j) } } else { $0.jours.insert(j) } } } label: {
                    Text(verbatim: String(nom.prefix(1)).uppercased()).font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(choisi ? Palette.surLagon : Palette.encre).background(choisi ? Palette.lagon : Palette.trait.opacity(0.5), in: .rect(cornerRadius: 10))
                }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: nom)).accessibilityAddTraits(choisi ? .isSelected : [])
            }
        }
    }
}
private extension Calendar { var francais: Calendar { var c = self; c.locale = Locale(identifier: "fr"); return c } }
