import Contenus
import Moteurs
import ReglesEchecs
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct ReglagesVue: View {
    @Environment(\.dismiss) private var fermer
    @State private var refus = false
    var body: some View {
        @Bindable var r = Reglages.commun
        @Bindable var p = Profil.commun
        NavigationStack {
            Form {
                Section("Échiquier") {
                    MiniEchiquier(position: .initiale).frame(maxWidth: 220).frame(maxWidth: .infinity).listRowSeparator(.hidden)
                    Picker("Couleurs", selection: $r.themeEchiquier) { ForEach(ThemeEchiquier.allCases) { Text($0.nom).tag($0) } }
                    if r.themeEchiquier == .personnel {
                        ColorPicker("Cases claires", selection: .init(get: { Color(hex: r.caseClaire) }, set: { r.caseClaire = $0.hex }), supportsOpacity: false)
                        ColorPicker("Cases foncées", selection: .init(get: { Color(hex: r.caseFoncee) }, set: { r.caseFoncee = $0.hex }), supportsOpacity: false)
                    }
                    Picker("Pièces", selection: $r.jeuPieces) { ForEach(JeuPieces.allCases) { Text($0.nom).tag($0) } }
                    Toggle("Montrer les coups légaux", isOn: $r.coupsLegaux)
                    Toggle("Coordonnées", isOn: $r.coordonnees)
                    Picker("Déplacement des pièces", selection: $r.vitesse) { ForEach(VitesseAnimation.allCases) { Text($0.nom).tag($0) } }
                    Toggle("Commandes pour gaucher", isOn: $r.gaucher)
                    Picker("Notation", selection: $r.notation) { Text("Française (C, F, T, D, R)").tag(StyleNotation.francaise); Text("Internationale (N, B, R, Q, K)").tag(StyleNotation.internationale) }
                }
                Section("Apparence et retours") {
                    Picker("Thème", selection: $r.apparence) { Text("Comme l'iPhone").tag(Apparence.systeme); Text("Clair").tag(Apparence.clair); Text("Sombre").tag(Apparence.sombre) }
                    Toggle("Sons", isOn: $r.sons)
                    Toggle("Vibrations", isOn: $r.vibrations)
                }
                Section("Objectifs") {
                    Stepper("\(p.d.objectifPuzzles) puzzles par jour", value: $p.d.objectifPuzzles, in: 1...50)
                    Toggle("Rappel quotidien", isOn: .init(get: { p.d.rappel }, set: { v in Task { refus = await !Rappels.regler(v) } }))
                    if p.d.rappel {
                        DatePicker("Heure", selection: .init(get: { Calendar.current.date(from: DateComponents(hour: p.d.rappelHeure, minute: p.d.rappelMinute)) ?? .now },
                                                             set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); p.d.rappelHeure = c.hour ?? 18; p.d.rappelMinute = c.minute ?? 0; Task { _ = await Rappels.regler(true) } }), displayedComponents: .hourAndMinute)
                    }
                }
                Section("Parcours") {
                    NavigationLink("Test de placement") { PlacementVue() }
                }
                Section {
                    Toggle("Fonctions en ligne", isOn: $r.enLigne)
                } header: { Text("Réseau") } footer: { Text("Désactivé par défaut. Une fois activé, sert seulement à importer tes parties publiques Lichess ou Chess.com quand tu le demandes, depuis Analyse › Importer.") }
                Section("Moteurs et données") {
                    NavigationLink("Moteurs") { MoteursVue() }.accessibilityIdentifier("moteurs")
                    NavigationLink("Sauvegarde") { SauvegardeVue() }
                    NavigationLink("Confidentialité") { ConfidentialiteVue() }.accessibilityIdentifier("confidentialite")
                    NavigationLink("Licences") { LicencesVue() }.accessibilityIdentifier("licences")
                }
                Section { Text("KazÉchecs \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · logiciel libre, AGPL-3.0").font(.footnote).foregroundStyle(Palette.encreDouce) }
            }
            .scrollContentBackground(.hidden).fondIle()
            .navigationTitle("Réglages").navigationBarTitleDisplayMode(.inline).toolbar { Button("Fermer") { fermer() } }
            .alert("Notifications refusées", isPresented: $refus) { Button("OK") {} } message: { Text("Autorise-les dans Réglages › Notifications › KazÉchecs.") }
        }
        .preferredColorScheme(r.apparence.schema)
    }
}
extension Apparence { var schema: ColorScheme? { switch self { case .systeme: nil; case .clair: .light; case .sombre: .dark } } }

/// Rappel local quotidien ; aucune notification distante.
enum Rappels {
    /// Renvoie `false` si l'autorisation est refusée.
    static func regler(_ actif: Bool) async -> Bool {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["rappel"])
        guard actif else { Profil.commun.d.rappel = false; return true }
        guard (try? await c.requestAuthorization(options: [.alert, .sound])) == true else { Profil.commun.d.rappel = false; return false }
        let n = UNMutableNotificationContent()
        n.title = String(localized: "Ta séance d'échecs")
        n.body = String(localized: "Dix minutes suffisent pour garder le rythme.")
        n.sound = .default
        let t = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: Profil.commun.d.rappelHeure, minute: Profil.commun.d.rappelMinute), repeats: true)
        do { try await c.add(UNNotificationRequest(identifier: "rappel", content: n, trigger: t)) } catch { Profil.commun.d.rappel = false; return false }
        Profil.commun.d.rappel = true
        return true
    }
}

// MARK: Moteurs

struct MoteursVue: View {
    @AppStorage("threads") private var threads = 2
    @State private var profil = Regie.profilChoisi
    @State private var etat = EtatAppareil()
    @AppStorage("hachage") private var hachage = 64
    @AppStorage("modeleMaia") private var modele = MoteurMaia.Modele.complet.rawValue
    @State private var mesure: String?
    @State private var mesureMaia: String?
    @State private var enCours = false
    var body: some View {
        Form {
            Section {
                fiche(Regie.commune.stockfish.identite, "Analyse, coach et adversaires de Stockfish")
                Picker("Profil", selection: $profil) {
                    Text("Économique").tag(ProfilCalcul?.some(.economique)); Text("Équilibré").tag(ProfilCalcul?.some(.equilibre)); Text("Performance").tag(ProfilCalcul?.some(.performance)); Text("Personnalisé").tag(ProfilCalcul?.none)
                }.accessibilityIdentifier("profil-calcul")
                if profil == nil {
                    Stepper("\(threads) cœurs", value: $threads, in: 1...max(1, ProcessInfo.processInfo.activeProcessorCount))
                    Picker("Mémoire", selection: $hachage) { ForEach([16, 32, 64, 128, 256], id: \.self) { Text("\($0) Mo").tag($0) } }
                }
                Button("Tester la vitesse") { testerStockfish() }.disabled(enCours).accessibilityIdentifier("vitesse")
                if let mesure { Text(verbatim: mesure).monospacedDigit().accessibilityIdentifier("mesure") }
            } footer: { Text("Le profil change la vitesse des calculs, jamais leur profondeur : les bilans restent aussi fiables. L'app réduit d'elle-même la charge si l'iPhone chauffe ou économise sa batterie.") }
            Section("En ce moment") {
                if let l = Lancement.total {
                    LabeledContent("Dernier lancement", value: String(localized: "\(l.formatted(.number.precision(.fractionLength(2)))) s, dont \(Lancement.progression.formatted(.number.precision(.fractionLength(2)))) s de lecture")).accessibilityIdentifier("lancement")
                }
                LabeledContent("Cœurs utilisés", value: "\(etat.reglages.threads)")
                LabeledContent("Table de calcul", value: "\(etat.reglages.hachage) Mo")
                LabeledContent("Mémoire de l'app", value: etat.memoire)
                LabeledContent("Température", value: etat.temperature)
                LabeledContent("Économie d'énergie", value: etat.economie ? String(localized: "Active") : String(localized: "Inactive"))
            }
            Section {
                fiche(Regie.commune.identiteMaia(MoteurMaia.Modele(rawValue: modele) ?? .complet), "Adversaires humains et regard humain sur tes erreurs")
                Picker("Modèle", selection: $modele) {
                    Text("5M, plus léger").tag(MoteurMaia.Modele.leger.rawValue)
                    Text("23M, plus fidèle").tag(MoteurMaia.Modele.complet.rawValue)
                }
                Button("Tester la vitesse") { testerMaia() }.disabled(enCours)
                if let mesureMaia { Text(verbatim: mesureMaia).monospacedDigit() }
            } footer: { Text("Maia ne calcule pas de variantes : elle prédit ce qu'un humain d'un niveau donné jouerait.") }
            if enCours { ProgressView("Mesure en cours…") }
        }
        .scrollContentBackground(.hidden).fondIle().navigationTitle("Moteurs").navigationBarTitleDisplayMode(.inline)
        .onChange(of: profil) { UserDefaults.standard.set(profil?.rawValue ?? "personnel", forKey: "profilCalcul") }
        .task(id: [profil?.rawValue ?? "", "\(threads)", "\(hachage)"]) { while !Task.isCancelled { etat = EtatAppareil(); try? await Task.sleep(for: .seconds(2)) } }
    }
    private func fiche(_ i: IdentiteMoteur, _ role: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: "\(i.nom) \(i.version)").font(.title3.bold()).fontDesign(.serif)
            Text(role)
            Text("Réseau : \(i.reseau)").font(.footnote).foregroundStyle(Palette.encreDouce)
            Text("Licence : \(i.licence)").font(.footnote).foregroundStyle(Palette.encreDouce)
            if let u = URL(string: i.source) { Link("Code source", destination: u).font(.footnote) }
        }.padding(.vertical, 4)
    }
    private func testerStockfish() {
        enCours = true; mesure = nil
        Task {
            // Position de milieu de jeu riche, toujours la même pour comparer.
            let g = Partie(depart: try! Position(fen: "r1bq1rk1/pp2bppp/2n1pn2/2pp4/3P1B2/2PBPN2/PP1N1PPP/R2QK2R w KQ - 0 9"))
            let r = try? await Regie.commune.evaluer(g, limite: .duree(.seconds(4)))
            if let l = r?.premiere { mesure = String(localized: "\(l.noeudsParSeconde.formatted()) nœuds par seconde, profondeur \(l.profondeur) en 4 s") } else { mesure = String(localized: "La mesure a échoué.") }
            enCours = false
        }
    }
    private func testerMaia() {
        enCours = true; mesureMaia = nil
        Task {
            do {
                _ = try await Regie.commune.predire(Partie(), elo: 1500, eloAdverse: 1500)
                let t = ContinuousClock.now
                for i in 0..<20 { _ = try await Regie.commune.predire(Partie(), elo: 1000 + i * 50, eloAdverse: 1500) }
                let s = (ContinuousClock.now - t) / 20
                let ms = Double(s.components.attoseconds) / 1e15 + Double(s.components.seconds) * 1000
                mesureMaia = String(localized: "\(ms.formatted(.number.precision(.fractionLength(1)))) ms par prédiction")
            } catch { mesureMaia = error.localizedDescription }
            enCours = false
        }
    }
}

// MARK: Sauvegarde

nonisolated struct FichierJSON: FileDocument {
    static let readableContentTypes = [UTType.json]
    var donnees: Data
    init(_ d: Data) { donnees = d }
    init(configuration c: ReadConfiguration) throws { donnees = c.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: donnees) }
}

struct SauvegardeVue: View {
    @State private var export: FichierJSON?
    @State private var importer = false
    @State private var lue: Sauvegarde.Controle?
    @State private var controle = false
    @State private var revenir = false
    @State private var message: String?
    @State private var effacer = false
    var body: some View {
        Form {
            Section {
                Button("Exporter ma progression") { do { export = FichierJSON(try Magasin.commun.sauvegarde()) } catch { message = error.localizedDescription } }
                Button("Restaurer une sauvegarde") { importer = true }.disabled(controle)
                if controle { ProgressView("Vérification du fichier…") }
                if let d = Magasin.commun.dateSecours { Button("Annuler la dernière restauration") { revenir = true }; Text("Copie faite le \(d.formatted(date: .abbreviated, time: .shortened))").font(.footnote).foregroundStyle(Palette.encreDouce) }
            } footer: { Text("Un seul fichier JSON contient tout : parties, leçons, puzzles, révisions, répertoire et objectifs. Garde-le avant de réinstaller l'app.") }
            Section { Button("Effacer ma progression", role: .destructive) { effacer = true } }
            if Magasin.commun.inaccessible { Section { Text("Ta progression n'a pas pu être ouverte. Elle est toujours sur ton iPhone : ferme l'app, puis rouvre-la. Ce que tu fais maintenant ne sera pas conservé.").foregroundStyle(Palette.letchi) } }
            if Magasin.commun.illisibles > 0 { Section { Text("Éléments illisibles, conservés sans être affichés : \(Magasin.commun.illisibles)").foregroundStyle(Palette.letchi) } }
            if let e = Magasin.commun.erreur { Section { Text("Dernier enregistrement en échec : \(e)").foregroundStyle(Palette.letchi) } }
        }
        .scrollContentBackground(.hidden).fondIle().navigationTitle("Sauvegarde").navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: .init(get: { export != nil }, set: { if !$0 { export = nil } }), document: export, contentType: .json, defaultFilename: "KazEchecs-\(Date.now.formatted(.iso8601.year().month().day()))") { r in
            switch r { case .success: message = String(localized: "Sauvegarde enregistrée."); case .failure(let e): message = e.localizedDescription }
        }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.json]) { r in
            do {
                let u = try r.get(), ouvert = u.startAccessingSecurityScopedResource()
                defer { if ouvert { u.stopAccessingSecurityScopedResource() } }
                let d = try Data(contentsOf: u)
                controle = true
                Task {
                    defer { controle = false }
                    do { lue = try await Sauvegarde.controlerEnFond(d) } catch { message = error.localizedDescription }
                }
            } catch { message = error.localizedDescription }
        }
        .alert("Remplacer ta progression ?", isPresented: .init(get: { lue != nil }, set: { if !$0 { lue = nil } }), presenting: lue) { c in
            Button("Remplacer", role: .destructive) { essayer(String(localized: "Progression restaurée et vérifiée.")) { try Magasin.commun.restaurer(c.sauvegarde) } }
            Button("Annuler", role: .cancel) {}
        } message: { c in Text(verbatim: resume(c)) }
        .alert("Revenir à la progression d'avant ?", isPresented: $revenir) {
            Button("Revenir", role: .destructive) { essayer(String(localized: "Progression d'avant remise en place.")) { try Magasin.commun.annulerRestauration() } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("La progression actuelle sera remplacée par celle d'avant la restauration.") }
        .alert("Tout effacer ?", isPresented: $effacer) {
            Button("Effacer", role: .destructive) { do { try Magasin.commun.toutEffacer(); message = String(localized: "Progression effacée.") } catch { message = error.localizedDescription } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Parties, leçons, puzzles et badges seront définitivement perdus.") }
        .alert("Sauvegarde", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } }), presenting: message) { _ in Button("OK") {} } message: { Text(verbatim: $0) }
    }
    private func essayer(_ reussite: String, _ f: () throws -> Void) {
        do { try f(); message = reussite } catch { message = error.localizedDescription }
    }
    private func resume(_ c: Sauvegarde.Controle) -> String {
        let s = c.sauvegarde
        var l = [String(localized: "Fichier du \(s.date.formatted(date: .abbreviated, time: .shortened)). Parties : \(s.parties.count). Leçons : \(s.lecons.count). Puzzles : \(s.puzzles.count). Révisions : \(s.cartes.count)."),
                 String(localized: "Les données actuelles de l'app seront remplacées. Une copie est gardée pour pouvoir revenir en arrière.")]
        if c.ignores > 0 { l.append(String(localized: "Éléments abîmés qui seront ignorés : \(c.ignores).")) }
        return l.joined(separator: "\n\n")
    }
}

/// Ce que les moteurs utilisent réellement, et l'état de l'iPhone.
struct EtatAppareil {
    let reglages = Regie.reglages()
    let economie = ProcessInfo.processInfo.isLowPowerModeEnabled
    let temperature: String = switch ProcessInfo.processInfo.thermalState {
    case .nominal: String(localized: "Normale")
    case .fair: String(localized: "Tiède")
    case .serious: String(localized: "Chaude")
    case .critical: String(localized: "Très chaude")
    @unknown default: "–"
    }
    /// Mémoire comptée par iOS pour l'app.
    let memoire: String = {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return r == KERN_SUCCESS ? "\(i.phys_footprint / 1_048_576) Mo" : "–"
    }()
}

// MARK: Confidentialité

struct ConfidentialiteVue: View {
    var body: some View {
        List {
            Section { Text("KazÉchecs ne collecte rien : ni compte, ni publicité, ni traceur, ni statistique envoyée.") }
            point("Ce qui est enregistré", "internaldrive", "Tes parties, leçons, puzzles, révisions, objectifs et réglages. Tout reste dans l'espace privé de l'app, sur ton iPhone, et sert seulement à ton entraînement.")
            point("Hors ligne", "airplane", "Jouer, apprendre, résoudre et analyser fonctionnent sans Internet : les moteurs sont dans l'app.")
            point("Services facultatifs", "network", "L'import de parties est désactivé au départ. Si tu l'actives, ton pseudo est envoyé à Lichess ou à Chess.com, au moment où tu lances l'import. Aucun mot de passe n'est demandé.")
            point("Exporter", "square.and.arrow.up", "La sauvegarde est un fichier lisible, non chiffré : elle contient tes parties et tes pseudos. Range-la où tu veux.")
            point("Supprimer", "trash", "« Effacer ma progression », dans Sauvegarde, supprime tout, copie de sécurité comprise. Supprimer l'app aussi.")
        }
        .scrollContentBackground(.hidden).fondIle().navigationTitle("Confidentialité").navigationBarTitleDisplayMode(.inline)
    }
    private func point(_ t: LocalizedStringKey, _ s: String, _ d: LocalizedStringKey) -> some View {
        Section { VStack(alignment: .leading, spacing: 6) { Label(t, systemImage: s).font(.headline); Text(d).foregroundStyle(Palette.encreDouce) }.padding(.vertical, 2) }
    }
}

// MARK: Licences

struct LicencesVue: View {
    private struct Element: Identifiable { var id: String { nom }; var nom: String; var detail: String; var licence: String; var url: String }
    private let elements = [
        Element(nom: "Stockfish 19", detail: "Moteur d'échecs, par les développeurs de Stockfish", licence: "GPLv3", url: "https://github.com/official-stockfish/Stockfish"),
        Element(nom: "Réseau nn-1a298aa575a0", detail: "Évaluation de Stockfish, entraîné sur des données de Leela Chess Zero (ODbL)", licence: "CC0 1.0", url: "https://github.com/official-stockfish/networks"),
        Element(nom: "Maia-3, 5M et 23M", detail: "Réseaux du CSSLab, université de Toronto, convertis en Core ML", licence: "AGPL-3.0", url: "https://github.com/CSSLab/maia3"),
        Element(nom: "Puzzles Lichess", detail: "100 000 puzzles choisis dans la base publique", licence: "CC0 1.0", url: "https://database.lichess.org/#puzzles"),
        Element(nom: "chess-openings", detail: "Noms d'ouvertures de Lichess, traduits en français", licence: "CC0 1.0", url: "https://github.com/lichess-org/chess-openings"),
        Element(nom: "Pièces « Terre cuite »", detail: "RhosGFX", licence: "CC0 1.0", url: "https://rhosgfx.itch.io"),
        Element(nom: "Pièces « Épuré »", detail: "chessnut, par Alexis Luengas", licence: "Apache 2.0", url: "https://github.com/LexLuengas/chessnut-pieces"),
        Element(nom: "Pièces « Classique »", detail: "merida, par Armando Hernández Marroquín", licence: "GPLv2 ou ultérieure", url: "https://github.com/lichess-org/lila"),
        Element(nom: "Glicko-2", detail: "Méthode de classement de Mark Glickman, réécrite pour l'app", licence: "domaine public", url: "http://www.glicko.net/glicko/glicko2.pdf"),
    ]
    var body: some View {
        List {
            Section {
                Text("KazÉchecs est un logiciel libre sous licence AGPL-3.0. Son code source complet est public.")
                Link("Code source de KazÉchecs", destination: URL(string: "https://github.com/Jeho974/Kazechecs")!)
                NavigationLink("Texte de la licence (en anglais)") { TexteLicence() }
            }
            Section("Éléments tiers") {
                ForEach(elements) { e in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: e.nom).font(.headline)
                        Text(verbatim: e.detail).font(.subheadline)
                        HStack { Text(verbatim: e.licence).font(.footnote).foregroundStyle(Palette.encreDouce); Spacer(); if let u = URL(string: e.url) { Link("Source", destination: u).font(.footnote) } }
                    }
                }
            }
            Section("Créations originales") { Text("Leçons, commentaires, glossaire, sons, icône et décors ont été créés pour KazÉchecs. Les coups des parties célèbres appartiennent au domaine public ; leurs commentaires sont originaux.") }
        }
        .scrollContentBackground(.hidden).fondIle().navigationTitle("Licences").navigationBarTitleDisplayMode(.inline)
    }
}
private struct TexteLicence: View {
    @State private var t = ""
    var body: some View {
        ScrollView { Text(verbatim: t).font(.caption.monospaced()).padding(12) }.fondIle().navigationTitle("AGPL-3.0").navigationBarTitleDisplayMode(.inline)
            .task { t = Bundle.main.url(forResource: "LICENSE", withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "" }
    }
}
