import AppIntents

/// Raccourcis et Siri : ils ouvrent l'app au bon endroit, sans droit particulier ni extension.
nonisolated struct OuvrirPuzzleDuJour: AppIntent {
    static let title: LocalizedStringResource = "Puzzle du jour"
    static let description = IntentDescription("Ouvre le puzzle du jour.")
    static let supportedModes: IntentModes = .foreground
    func perform() async throws -> some IntentResult {
        await MainActor.run { Navigateur.commun.ouvrir(.session(.jour)) }
        return .result()
    }
}
nonisolated struct OuvrirSeance: AppIntent {
    static let title: LocalizedStringResource = "Commencer ma séance"
    static let description = IntentDescription("Ouvre la séance d'entraînement du jour.")
    static let supportedModes: IntentModes = .foreground
    func perform() async throws -> some IntentResult {
        await MainActor.run { Navigateur.commun.onglet = .accueil; Navigateur.commun.demandeSeance = true }
        return .result()
    }
}
nonisolated struct OuvrirAnalyse: AppIntent {
    static let title: LocalizedStringResource = "Analyser une position"
    static let description = IntentDescription("Ouvre l'échiquier d'analyse.")
    static let supportedModes: IntentModes = .foreground
    func perform() async throws -> some IntentResult {
        await MainActor.run { Navigateur.commun.ouvrir(.libre(nil)) }
        return .result()
    }
}
nonisolated struct RaccourcisKazEchecs: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OuvrirPuzzleDuJour(), phrases: ["Puzzle du jour dans \(.applicationName)", "Ouvre le puzzle du jour de \(.applicationName)"], shortTitle: "Puzzle du jour", systemImageName: "puzzlepiece")
        AppShortcut(intent: OuvrirSeance(), phrases: ["Commence ma séance dans \(.applicationName)", "Entraîne-moi avec \(.applicationName)"], shortTitle: "Ma séance", systemImageName: "figure.run")
        AppShortcut(intent: OuvrirAnalyse(), phrases: ["Analyse une position dans \(.applicationName)"], shortTitle: "Analyser", systemImageName: "chart.xyaxis.line")
    }
}
