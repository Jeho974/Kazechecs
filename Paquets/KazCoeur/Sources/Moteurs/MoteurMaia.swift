#if canImport(CoreML)
import CoreML
import Foundation
import ReglesEchecs

/// Maia-3 exécuté par Core ML. Aucune recherche : une seule évaluation du réseau par position.
public actor MoteurMaia: MoteurEchecs, PredicteurHumain {
    public enum Modele: String, Sendable, CaseIterable, Codable {
        case leger = "Maia3-5M", complet = "Maia3-23M"
    }
    /// Plage de niveaux couverte par les données d'entraînement (classements Lichess).
    public static let niveaux = 600...2600

    public nonisolated let identite: IdentiteMoteur
    private let url: URL
    private let unites: MLComputeUnits
    private var modele: MLModel?
    /// Niveau utilisé par `analyser` lorsque Maia est interrogé comme un moteur ordinaire.
    private var elo = 1500
    private var multiPV = 1

    /// `url` : modèle compilé (`.mlmodelc`) ou paquet (`.mlpackage`, compilé à la volée).
    public init(url: URL, modele: Modele = .leger, unites: MLComputeUnits = .all) {
        self.url = url; self.unites = unites
        identite = IdentiteMoteur(nom: "Maia", version: "3", reseau: modele.rawValue, licence: "AGPL-3.0",
                                  source: "https://github.com/CSSLab/maia3")
    }

    public var estDemarre: Bool { modele != nil }

    public func demarrer() async throws {
        guard modele == nil else { return }
        guard FileManager.default.fileExists(atPath: url.path) else { throw ErreurMoteur.reseauAbsent(url.lastPathComponent) }
        let c = MLModelConfiguration()
        c.computeUnits = unites
        do {
            let compile = url.pathExtension == "mlmodelc" ? url : try await MLModel.compileModel(at: url)
            if modele == nil { modele = try await MLModel.load(contentsOf: compile, configuration: c) }
        } catch { throw ErreurMoteur.demarrageImpossible("Maia") }
    }

    public func predire(_ partie: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia {
        try await predire(positions: partie.positions, elo: elo, eloAdverse: eloAdverse)
    }

    public func predire(positions: [Position], elo: Int, eloAdverse: Int) async throws -> PredictionMaia {
        guard let p = positions.last, !p.coupsLegaux().isEmpty else { throw ErreurMoteur.aucunCoup }
        try await demarrer()
        guard let modele else { throw ErreurMoteur.nonDemarre }
        func niveau(_ e: Int) -> MLFeatureValue {
            MLFeatureValue(shapedArray: MLShapedArray<Float>(scalars: [Float(min(max(e, Self.niveaux.lowerBound), Self.niveaux.upperBound))], shape: [1]))
        }
        let entree = try MLDictionaryFeatureProvider(dictionary: [
            "plateau": MLFeatureValue(shapedArray: MLShapedArray<Float>(scalars: EncodageMaia.encoder(positions), shape: [1, 64, 96])),
            "elo": niveau(elo), "eloAdverse": niveau(eloAdverse),
        ])
        let s = try executer(modele, entree)
        guard let coups = s.featureValue(for: "coups")?.shapedArrayValue(of: Float.self)?.scalars,
              let issue = s.featureValue(for: "issue")?.shapedArrayValue(of: Float.self)?.scalars,
              coups.count == EncodageMaia.nombreDeCoups, issue.count == 3 else { throw ErreurMoteur.demarrageImpossible("Maia") }
        return PredictionMaia(logitsCoups: { coups[$0] }, logitsIssue: issue, position: p)
    }

    /// Prédiction synchrone, sérialisée par l'acteur.
    private func executer(_ m: MLModel, _ entree: any MLFeatureProvider) throws -> any MLFeatureProvider { try m.prediction(from: entree) }

    // MARK: MoteurEchecs

    public func regler(_ r: ReglagesMoteur) { elo = r.eloLimite ?? 1500; multiPV = r.multiPV }
    public func nouvellePartie() {}
    public func arreter() {}
    public func liberer() { modele = nil }

    public func analyser(_ partie: Partie, limite: LimiteRecherche) async throws -> AsyncStream<EvenementMoteur> {
        let debut = ContinuousClock.now
        let r = try await predire(partie, elo: elo, eloAdverse: elo)
        let duree = ContinuousClock.now - debut
        let e = Evaluation(centipions: Int(((r.gain - r.perte) * 500).rounded()), gain: Int(r.gain * 1000),
                           nulle: Int(r.nulle * 1000), perte: Int(r.perte * 1000))
        let permis = r.candidats.filter { limite.coupsAutorises.isEmpty || limite.coupsAutorises.contains($0.coup) }
        return AsyncStream { s in
            for (i, c) in permis.prefix(multiPV).enumerated() {
                s.yield(.ligne(LigneAnalyse(rang: i + 1, profondeur: 1, evaluation: e, coups: [c.coup], noeuds: 1, duree: duree)))
            }
            s.yield(.meilleurCoup(permis.first?.coup))
            s.finish()
        }
    }
}
#endif
