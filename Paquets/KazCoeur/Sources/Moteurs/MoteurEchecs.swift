import Foundation
import ReglesEchecs

/// Évaluation du point de vue des Blancs ou du camp au trait, selon le contexte documenté par l'appelant.
public struct Evaluation: Sendable, Hashable, Codable {
    /// Centipions ; ±30 000 lorsqu'un mat est annoncé.
    public var centipions: Int
    /// Mat en n coups (positif : on mate ; négatif : on est maté ; 0 : déjà maté).
    public var mat: Int?
    /// Probabilités pour mille selon le modèle gain/nulle/perte du moteur.
    public var gain: Int?, nulle: Int?, perte: Int?

    public init(centipions: Int, mat: Int? = nil, gain: Int? = nil, nulle: Int? = nil, perte: Int? = nil) {
        self.centipions = centipions; self.mat = mat; self.gain = gain; self.nulle = nulle; self.perte = perte
    }
    public var inverse: Evaluation {
        Evaluation(centipions: -centipions, mat: mat.map { -$0 }, gain: perte, nulle: nulle, perte: gain)
    }
    /// Passe du point de vue du camp au trait à celui des Blancs (et inversement).
    public func pourBlancs(trait: Couleur) -> Evaluation { trait == .blanc ? self : inverse }

    /// Probabilité de gain pratique (0…1) d'un joueur humain, fonction logistique de l'évaluation.
    /// Coefficient publié par Lichess (« Accuracy metric ») : 0,00368208.
    public var probabiliteDeGain: Double {
        if let m = mat { return m > 0 || (m == 0 && centipions > 0) ? 1 : 0 }
        return 1 / (1 + exp(-0.00368208 * Double(max(-1500, min(1500, centipions)))))
    }
    /// « +1,3 », « −0,4 », « M3 », « −M2 ».
    public var texte: String {
        if let m = mat { return m > 0 ? "M\(m)" : m < 0 ? "−M\(-m)" : "mat" }
        let v = abs(Double(centipions)) / 100
        let s = String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
        return s == "0,0" ? "0,0" : (centipions > 0 ? "+" : "−") + s
    }
}

public struct LigneAnalyse: Sendable, Hashable {
    public var rang: Int
    public var profondeur: Int
    /// Du point de vue du camp au trait dans la position analysée.
    public var evaluation: Evaluation
    public var coups: [Coup]
    public var noeuds: Int
    public var noeudsParSeconde: Int
    public var duree: Duration
    /// Faux si le score n'est encore qu'une borne.
    public var estExacte: Bool

    public init(rang: Int, profondeur: Int, evaluation: Evaluation, coups: [Coup], noeuds: Int = 0,
                noeudsParSeconde: Int = 0, duree: Duration = .zero, estExacte: Bool = true) {
        self.rang = rang; self.profondeur = profondeur; self.evaluation = evaluation; self.coups = coups
        self.noeuds = noeuds; self.noeudsParSeconde = noeudsParSeconde; self.duree = duree; self.estExacte = estExacte
    }
}

public struct LimiteRecherche: Sendable, Hashable {
    public var profondeur: Int?
    public var noeuds: Int?
    public var duree: Duration?
    /// Si non vide, seuls ces coups sont examinés.
    public var coupsAutorises: [Coup] = []

    public init(profondeur: Int? = nil, noeuds: Int? = nil, duree: Duration? = nil, coupsAutorises: [Coup] = []) {
        self.profondeur = profondeur; self.noeuds = noeuds; self.duree = duree; self.coupsAutorises = coupsAutorises
    }
    public static let infinie = LimiteRecherche()
    public static func profondeur(_ n: Int) -> Self { .init(profondeur: n) }
    public static func noeuds(_ n: Int) -> Self { .init(noeuds: n) }
    public static func duree(_ d: Duration) -> Self { .init(duree: d) }
}

public enum EvenementMoteur: Sendable {
    case ligne(LigneAnalyse)
    case meilleurCoup(Coup?)
}

public struct ReglagesMoteur: Sendable, Hashable, Codable {
    public var threads: Int
    /// Taille de la table de hachage, en mébioctets.
    public var hachage: Int
    public var multiPV: Int
    /// Force limitée (Elo Stockfish 1320…3190) ; `nil` pour la force maximale.
    public var eloLimite: Int?
    public init(threads: Int = 2, hachage: Int = 64, multiPV: Int = 1, eloLimite: Int? = nil) {
        self.threads = threads; self.hachage = hachage; self.multiPV = multiPV; self.eloLimite = eloLimite
    }
    /// Réduit la charge si l'appareil chauffe ou économise l'énergie.
    public func adaptes(chaleur: ProcessInfo.ThermalStateCompat, economie: Bool) -> ReglagesMoteur {
        var r = self
        switch chaleur {
        case .normale: break
        case .elevee: r.threads = max(1, threads / 2)
        case .critique: r.threads = 1; r.hachage = min(hachage, 32)
        }
        if economie { r.threads = 1 }
        return r
    }
}

/// Charge demandée à l'iPhone. La profondeur des bilans ne change pas : seule la vitesse dépend du profil.
public enum ProfilCalcul: String, Sendable, Codable, CaseIterable, Identifiable {
    case economique, equilibre, performance
    public var id: String { rawValue }
    public func reglages(coeurs: Int, memoire: UInt64) -> ReglagesMoteur {
        let grande = memoire >= 6_000_000_000
        switch self {
        case .economique: return ReglagesMoteur(threads: 1, hachage: 32)
        case .equilibre: return ReglagesMoteur(threads: min(2, max(1, coeurs - 1)), hachage: 64)
        // Deux cœurs restent libres pour l'affichage et le système.
        case .performance: return ReglagesMoteur(threads: min(4, max(1, coeurs - 2)), hachage: grande ? 192 : 96)
        }
    }
}

extension ProcessInfo {
    public enum ThermalStateCompat: Sendable { case normale, elevee, critique }
    public var chaleur: ThermalStateCompat {
        #if canImport(Darwin)
        switch thermalState {
        case .nominal, .fair: .normale
        case .serious: .elevee
        case .critical: .critique
        @unknown default: .elevee
        }
        #else
        .normale
        #endif
    }
}

public struct IdentiteMoteur: Sendable, Hashable, Identifiable {
    public var id: String { nom }
    public var nom: String
    public var version: String
    public var reseau: String
    public var licence: String
    public var source: String
    public init(nom: String, version: String, reseau: String, licence: String, source: String) {
        self.nom = nom; self.version = version; self.reseau = reseau; self.licence = licence; self.source = source
    }
}

public enum ErreurMoteur: Error, LocalizedError, Equatable {
    case reseauAbsent(String), demarrageImpossible(String), positionRefusee, nonDemarre, aucunCoup
    public var errorDescription: String? {
        switch self {
        case .reseauAbsent(let n): "Le réseau « \(n) » est absent ou incomplet."
        case .demarrageImpossible(let n): "Le moteur \(n) n'a pas pu démarrer."
        case .positionRefusee: "Le moteur a refusé cette position."
        case .nonDemarre: "Le moteur n'est pas démarré."
        case .aucunCoup: "Aucun coup possible dans cette position."
        }
    }
}

/// Contrat commun à tous les moteurs embarqués dans le processus de l'app.
public protocol MoteurEchecs: Actor {
    nonisolated var identite: IdentiteMoteur { get }
    /// Charge le réseau et prépare les threads. Sans effet si le moteur est déjà prêt.
    func demarrer() async throws
    func regler(_ r: ReglagesMoteur) async throws
    /// Oublie la partie précédente.
    func nouvellePartie() async
    /// Lance une analyse. Une analyse déjà en cours est arrêtée proprement avant.
    /// Annuler la lecture du flux arrête la recherche.
    func analyser(_ partie: Partie, limite: LimiteRecherche) async throws -> AsyncStream<EvenementMoteur>
    /// Arrête la recherche ; le flux se termine par le meilleur coup trouvé.
    func arreter() async
    /// Libère le réseau, la table de hachage et les threads.
    func liberer() async
}

public struct ResultatAnalyse: Sendable {
    public var meilleur: Coup?
    /// Lignes finales triées par rang.
    public var lignes: [LigneAnalyse]
    public var premiere: LigneAnalyse? { lignes.first }
}

/// Lignes d'une recherche en cours, toutes différentes.
/// Un coup qui monte d'un rang échange sa place avec l'ancien occupant, au lieu d'apparaître deux fois jusqu'à la profondeur suivante.
public struct LignesEnCours: Sendable {
    private var parRang: [Int: LigneAnalyse] = [:]
    public init() {}
    public var lignes: [LigneAnalyse] { parRang.values.sorted { $0.rang < $1.rang } }
    /// Une simple borne ne remplace jamais un score exact. Renvoie faux si la ligne est ignorée.
    @discardableResult public mutating func recevoir(_ l: LigneAnalyse) -> Bool {
        let ancienne = parRang[l.rang]
        guard l.estExacte || ancienne == nil else { return false }
        if let c = l.coups.first, let j = parRang.first(where: { $0.key != l.rang && $0.value.coups.first == c })?.key {
            parRang[j] = ancienne
            parRang[j]?.rang = j
        }
        parRang[l.rang] = l
        return true
    }
}

extension MoteurEchecs {
    /// Analyse complète, jusqu'à la limite donnée.
    public func resultat(_ partie: Partie, limite: LimiteRecherche) async throws -> ResultatAnalyse {
        var suivi = LignesEnCours(), meilleur: Coup?
        for await e in try await analyser(partie, limite: limite) {
            switch e {
            case .ligne(let l): suivi.recevoir(l)
            case .meilleurCoup(let c): meilleur = c
            }
        }
        try Task.checkCancellation()
        return ResultatAnalyse(meilleur: meilleur, lignes: suivi.lignes)
    }
    public func resultat(_ p: Position, limite: LimiteRecherche) async throws -> ResultatAnalyse {
        try await resultat(Partie(depart: p), limite: limite)
    }
}
