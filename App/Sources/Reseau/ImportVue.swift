import ReglesEchecs
import SwiftUI
import UniformTypeIdentifiers

/// Téléchargement de parties publiques, une requête à la fois, seulement à la demande.
enum ImportEnLigne {
    enum Site: String, CaseIterable, Identifiable { case lichess, chesscom; var id: String { rawValue }; var nom: String { self == .lichess ? "Lichess" : "Chess.com" } }
    enum Erreur: Error, LocalizedError {
        case pseudo, limite, reponse(Int), aucune
        var errorDescription: String? {
            switch self {
            case .pseudo: String(localized: "Ce joueur est introuvable.")
            case .limite: String(localized: "Le site demande de patienter. Réessaie dans une minute.")
            case .reponse(let n): String(localized: "Le site a répondu avec l'erreur \(n).")
            case .aucune: String(localized: "Aucune partie publique trouvée.")
            }
        }
    }
    static func pgn(_ s: Site, _ pseudo: String) async throws -> String {
        guard pseudo.range(of: "^[A-Za-z0-9_-]{2,30}$", options: .regularExpression) != nil else { throw Erreur.pseudo }
        switch s {
        case .lichess:
            return try await lire(URL(string: "https://lichess.org/api/games/user/\(pseudo)?max=30&opening=true")!, "application/x-chess-pgn")
        case .chesscom:
            struct Archives: Decodable { var archives: [URL] }
            let j = try await lire(URL(string: "https://api.chess.com/pub/player/\(pseudo.lowercased())/games/archives")!, "application/json")
            guard let mois = try JSONDecoder().decode(Archives.self, from: Data(j.utf8)).archives.last, mois.scheme == "https", mois.host() == "api.chess.com" else { throw Erreur.aucune }
            return try await lire(mois.appending(path: "pgn"), "application/x-chess-pgn")
        }
    }
    private static func lire(_ u: URL, _ type: String) async throws -> String {
        var r = URLRequest(url: u, timeoutInterval: 30)
        r.setValue(type, forHTTPHeaderField: "Accept")
        r.setValue("KazEchecs (application iOS libre)", forHTTPHeaderField: "User-Agent")
        let (d, rep) = try await URLSession(configuration: .ephemeral).data(for: r)
        switch (rep as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return LecteurPGN.texte(d)
        case 404: throw Erreur.pseudo
        case 429: throw Erreur.limite
        case let n: throw Erreur.reponse(n)
        }
    }
}

/// Lecture de nombreuses parties hors du fil principal, sans rien écrire.
nonisolated struct LectureImport: Sendable {
    var parties: [PartieJouee] = []
    var doublons = 0
    var illisibles = 0

    enum Source: Sendable { case fichier(Data), texte(String) }
    static let tailleMax = 60_000_000

    @concurrent static func decouper(_ s: Source) async -> [String] {
        switch s {
        case .fichier(let d): LecteurPGN.decouper(LecteurPGN.texte(d))
        case .texte(let t): LecteurPGN.decouper(t)
        }
    }
    /// `pseudos` : noms du joueur en minuscules, pour savoir quel camp était le sien.
    @concurrent static func lire(_ l: [String], origine: PartieJouee.Origine, pseudos: Set<String>, connus: Doublons, avancement: @Sendable (Int) -> Void = { _ in }) async throws -> LectureImport {
        var r = LectureImport(), connus = connus
        for (i, t) in l.enumerated() {
            try Task.checkCancellation()
            if i % 20 == 0 { avancement(i) }
            guard let p = lire(t, origine, pseudos) else { r.illisibles += 1; continue }
            guard let k = p.identite, connus.nouvelle(k) else { r.doublons += 1; continue }
            r.parties.append(p)
        }
        avancement(l.count)
        return r
    }
    private static func lire(_ t: String, _ o: PartieJouee.Origine, _ pseudos: Set<String>) -> PartieJouee? {
        guard let a = try? LecteurPGN.lire(t, variantes: false), !a.lignePrincipale.isEmpty, ["Standard", "From Position"].contains(a.entetes["Variant"] ?? "Standard") else { return nil }
        let camp: Couleur? = pseudos.contains(a.entetes["White"]?.lowercased() ?? "") ? .blanc : pseudos.contains(a.entetes["Black"]?.lowercased() ?? "") ? .noir : nil
        return PartieJouee(arbre: a, origine: o, camp: camp)
    }
}

struct ImportVue: View {
    @Environment(Navigateur.self) private var nav
    @State private var texte = ""
    @State private var fichier = false
    @State private var message: (String, Bulle.Ton)?
    @State private var site = ImportEnLigne.Site.lichess
    @State private var pseudo = ""
    @State private var charge = false
    @State private var tache: Task<Void, Never>?
    /// Parties lues sur le total, pendant un import.
    @State private var avancement: (Int, Int)?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let (t, ton) = message { Bulle(texte: Text(verbatim: t), ton: ton).accessibilityIdentifier("message-import") }
                if tache != nil {
                    Carte {
                        if let (n, total) = avancement { ProgressView(value: Double(n), total: Double(max(total, 1))) { Text("Partie \(n) sur \(total)") } } else { ProgressView(charge ? "Téléchargement…" : "Lecture du fichier…") }
                        Button("Annuler l'import", role: .cancel) { tache?.cancel() }.buttonStyle(.secondaire)
                    }
                }
                Carte {
                    TitreSection("Texte PGN ou FEN")
                    TextEditor(text: $texte).font(.footnote.monospaced()).frame(height: 130).scrollContentBackground(.hidden).padding(6).background(Palette.fond, in: .rect(cornerRadius: 10)).autocorrectionDisabled().textInputAutocapitalization(.never).accessibilityLabel("Texte à importer").accessibilityIdentifier("texte-import")
                    PasteButton(payloadType: String.self) { l in Task { @MainActor in texte = l.first ?? "" } }
                    Button("Ouvrir") { ouvrir(texte) }.buttonStyle(.principal).disabled(tache != nil || texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("ouvrir-import")
                }
                Carte {
                    TitreSection("Fichier")
                    Button("Choisir un fichier PGN") { fichier = true }.buttonStyle(.secondaire).disabled(tache != nil)
                }
                Carte {
                    TitreSection("Parties en ligne")
                    if Reglages.commun.enLigne {
                        Picker("Site", selection: $site) { ForEach(ImportEnLigne.Site.allCases) { Text(verbatim: $0.nom).tag($0) } }.pickerStyle(.segmented)
                        TextField("Ton pseudo", text: $pseudo).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
                        Button("Importer mes parties récentes") { telecharger() }.buttonStyle(.principal).disabled(tache != nil || pseudo.isEmpty)
                        Text(site == .lichess ? "Tes 30 dernières parties publiques." : "Tes parties publiques du dernier mois joué, 60 au plus.").font(.footnote).foregroundStyle(Palette.encreDouce)
                    } else {
                        Text("Cette fonction utilise Internet. Elle est désactivée tant que tu ne l'actives pas.").foregroundStyle(Palette.encreDouce)
                        Button("Activer les fonctions en ligne") { Reglages.commun.enLigne = true }.buttonStyle(.secondaire)
                    }
                }
            }
            .padding(16)
        }
        .fondIle().navigationTitle("Importer").navigationBarTitleDisplayMode(.inline)
        .onAppear { choisirPseudo() }
        .onChange(of: site) { choisirPseudo() }
        .fileImporter(isPresented: $fichier, allowedContentTypes: [UTType(filenameExtension: "pgn") ?? .plainText, .plainText]) { r in
            do {
                let u = try r.get(), ouvert = u.startAccessingSecurityScopedResource()
                defer { if ouvert { u.stopAccessingSecurityScopedResource() } }
                guard (try u.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= LectureImport.tailleMax else { message = (String(localized: "Ce fichier dépasse 60 Mo. Coupe-le en plusieurs fichiers."), .faux); return }
                ouvrir(.fichier(try Data(contentsOf: u)))
            } catch { message = (error.localizedDescription, .faux) }
        }
    }
    private func choisirPseudo() { pseudo = site == .lichess ? Profil.commun.d.pseudoLichess : Profil.commun.d.pseudoChesscom }

    private func ouvrir(_ t: String) {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if let p = try? Position(fen: s) { nav.analyse.append(.libre(p.fen)) } else { ouvrir(.texte(s)) }
    }
    /// Une seule partie s'ouvre dans l'analyse ; plusieurs rejoignent la bibliothèque.
    private func ouvrir(_ s: LectureImport.Source) {
        lancer {
            let l = await LectureImport.decouper(s)
            try Task.checkCancellation()
            guard l.count <= 1 else { try await ajouter(l, .pgn); return }
            let t = l.first ?? ""
            _ = try LecteurPGN.lire(t)
            nav.analyse.append(.pgn(t))
        }
    }
    private func telecharger() {
        let s = site, p = pseudo
        lancer {
            charge = true
            let t = try await ImportEnLigne.pgn(s, p)
            charge = false
            if s == .lichess { Profil.commun.d.pseudoLichess = p } else { Profil.commun.d.pseudoChesscom = p }
            let l = await LectureImport.decouper(.texte(t))
            guard !l.isEmpty else { throw ImportEnLigne.Erreur.aucune }
            try await ajouter(Array(l.suffix(60)), s == .lichess ? .lichess : .chesscom)
        }
    }
    private func lancer(_ f: @escaping () async throws -> Void) {
        guard tache == nil else { return }
        message = nil; avancement = nil
        tache = Task {
            do { try await f() } catch {
                message = error is CancellationError || (error as? URLError)?.code == .cancelled ? (String(localized: "Import annulé. Rien n'a été ajouté."), .attention) : (error.localizedDescription, .faux)
            }
            tache = nil; charge = false; avancement = nil
        }
    }
    /// Rien n'est écrit avant la fin de la lecture : un import annulé ne laisse aucune trace.
    private func ajouter(_ l: [String], _ o: PartieJouee.Origine) async throws {
        let total = l.count, d = Profil.commun.d
        avancement = (0, total)
        let r = try await LectureImport.lire(l, origine: o, pseudos: Set([d.pseudoLichess, d.pseudoChesscom].filter { !$0.isEmpty }.map { $0.lowercased() }), connus: Magasin.commun.doublons) { n in
            Task { @MainActor in if avancement != nil { avancement = (n, total) } }
        }
        try Task.checkCancellation()
        Magasin.commun.ajouter(r.parties)
        if let e = Magasin.commun.erreur { message = (e, .faux); return }
        let n = r.parties.count
        var t = [String(localized: "\(n) parties ajoutées à ta bibliothèque.")]
        if r.doublons > 0 { t.append(String(localized: "\(r.doublons) parties déjà présentes.")) }
        if r.illisibles > 0 { t.append(String(localized: "\(r.illisibles) parties illisibles ignorées.")) }
        message = (t.joined(separator: " "), n > 0 ? .juste : .attention)
    }
}
