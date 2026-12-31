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
        r.setValue("KazEchecs/1.0 (application iOS libre)", forHTTPHeaderField: "User-Agent")
        let (d, rep) = try await URLSession(configuration: .ephemeral).data(for: r)
        switch (rep as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return String(decoding: d, as: UTF8.self)
        case 404: throw Erreur.pseudo
        case 429: throw Erreur.limite
        case let n: throw Erreur.reponse(n)
        }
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let (t, ton) = message { Bulle(texte: Text(verbatim: t), ton: ton) }
                Carte {
                    TitreSection("Texte PGN ou FEN")
                    TextEditor(text: $texte).font(.footnote.monospaced()).frame(height: 130).scrollContentBackground(.hidden).padding(6).background(Palette.fond, in: .rect(cornerRadius: 10)).autocorrectionDisabled().textInputAutocapitalization(.never).accessibilityLabel("Texte à importer").accessibilityIdentifier("texte-import")
                    PasteButton(payloadType: String.self) { l in Task { @MainActor in texte = l.first ?? "" } }
                    Button("Ouvrir") { ouvrir(texte) }.buttonStyle(.principal).disabled(texte.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("ouvrir-import")
                }
                Carte {
                    TitreSection("Fichier")
                    Button("Choisir un fichier PGN") { fichier = true }.buttonStyle(.secondaire)
                }
                Carte {
                    TitreSection("Parties en ligne")
                    if Reglages.commun.enLigne {
                        Picker("Site", selection: $site) { ForEach(ImportEnLigne.Site.allCases) { Text(verbatim: $0.nom).tag($0) } }.pickerStyle(.segmented)
                        TextField("Ton pseudo", text: $pseudo).textFieldStyle(.roundedBorder).autocorrectionDisabled().textInputAutocapitalization(.never)
                        Button("Importer mes parties récentes") { telecharger() }.buttonStyle(.principal).disabled(charge || pseudo.isEmpty)
                        if charge { ProgressView("Téléchargement…") }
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
                let d = try Data(contentsOf: u)
                ouvrir(String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) ?? "")
            } catch { message = (error.localizedDescription, .faux) }
        }
    }
    private func choisirPseudo() { pseudo = site == .lichess ? Profil.commun.d.pseudoLichess : Profil.commun.d.pseudoChesscom }

    /// Une FEN ou une seule partie s'ouvre dans l'analyse ; plusieurs parties rejoignent la bibliothèque.
    private func ouvrir(_ t: String) {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if let p = try? Position(fen: s) { nav.analyse.append(.libre(p.fen)); return }
        let l = LecteurPGN.decouper(s)
        if l.count <= 1 {
            do { _ = try LecteurPGN.lire(s); nav.analyse.append(.pgn(s)) } catch { message = (error.localizedDescription, .faux) }
        } else { ajouter(l, .pgn, nil) }
    }
    private func telecharger() {
        charge = true; message = nil
        let s = site, p = pseudo
        Task {
            defer { charge = false }
            do {
                let t = try await ImportEnLigne.pgn(s, p)
                if s == .lichess { Profil.commun.d.pseudoLichess = p } else { Profil.commun.d.pseudoChesscom = p }
                let l = LecteurPGN.decouper(t)
                guard !l.isEmpty else { throw ImportEnLigne.Erreur.aucune }
                ajouter(Array(l.suffix(60)), s == .lichess ? .lichess : .chesscom, p)
            } catch { message = (error.localizedDescription, .faux) }
        }
    }
    private func ajouter(_ l: [String], _ o: PartieJouee.Origine, _ pseudo: String?) {
        var n = 0, echecs = 0
        let connus = Set(Magasin.commun.parties.map { "\($0.blancs)|\($0.noirs)|\($0.coups)" })
        for t in l {
            guard let a = try? LecteurPGN.lire(t), !a.lignePrincipale.isEmpty, (a.entetes["Variant"] ?? "Standard") == "Standard" || a.entetes["Variant"] == "From Position" else { echecs += 1; continue }
            let camp: Couleur? = pseudo.flatMap { p in a.entetes["White"]?.lowercased() == p.lowercased() ? .blanc : a.entetes["Black"]?.lowercased() == p.lowercased() ? .noir : nil }
            var p = PartieJouee(arbre: a, origine: o, camp: camp)
            guard !connus.contains("\(p.blancs)|\(p.noirs)|\(p.coups)") else { continue }
            if let u = a.entetes["Site"] ?? a.entetes["Link"], u.hasPrefix("https://"), o != .pgn { p.id = u }
            Magasin.commun.enregistrer(p); n += 1
        }
        message = (String(localized: "\(n) parties ajoutées à ta bibliothèque.") + (echecs > 0 ? " " + String(localized: "\(echecs) parties illisibles ignorées.") : ""), n > 0 ? .juste : .attention)
    }
}
