import Coach
import Foundation
import FoundationModels

/// Reformulation facultative par le modèle d'Apple, entièrement sur l'iPhone. Le texte d'origine reste la référence :
/// une phrase qui cite un coup, une case ou un nombre absent des faits est jetée.
@MainActor enum Reformulation {
    static var disponible: Bool {
        let m = SystemLanguageModel.default
        guard case .available = m.availability else { return false }
        return m.supportsLocale(Locale(identifier: "fr_FR"))
    }
    static var voulue: Bool {
        get { UserDefaults.standard.bool(forKey: "reformulation") }
        set { UserDefaults.standard.set(newValue, forKey: "reformulation") }
    }
    static var active: Bool { voulue && disponible }

    static func dire(_ texte: String, niveau: NiveauExplication) async -> String? {
        let ton = switch niveau { case .debutant: "à un débutant, avec des mots simples"; case .intermediaire: "à un joueur de club"; case .avance: "à un joueur confirmé" }
        let s = LanguageModelSession(instructions: """
            Tu es un professeur d'échecs français. Tu reformules une explication \(ton), en tutoyant, en deux phrases au plus.
            Garde exactement les coups, les cases et les nombres. N'ajoute aucun coup, aucune variante, aucun conseil.
            """)
        guard let r = try? await s.respond(to: "Reformule : \(texte)").content, Fidelite.respecte(r, original: texte) else { return nil }
        return r.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
