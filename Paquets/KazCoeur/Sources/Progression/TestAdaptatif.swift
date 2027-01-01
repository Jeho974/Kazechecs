import Foundation

/// Test de niveau : chaque réponse affine une estimation, et la question suivante vise la zone encore incertaine.
/// L'échelle est celle de l'app ; ce n'est pas un classement officiel.
public struct TestAdaptatif: Sendable, Codable, Hashable {
    public static let minimum = 10, maximum = 25
    private static let grille = Array(stride(from: 300.0, through: 2500, by: 50))
    private var poids: [Double]
    public private(set) var reponses = 0
    public private(set) var justes = 0

    /// `attendu` : niveau déclaré par le joueur, pris comme simple point de départ.
    public init(attendu: Double = 1000) {
        poids = Self.normaliser(Self.grille.map { exp(-pow(($0 - attendu) / 500, 2) / 2) })
    }
    private static func normaliser(_ p: [Double]) -> [Double] { let s = p.reduce(0, +); return p.map { $0 / s } }

    public var niveau: Double { zip(Self.grille, poids).reduce(0) { $0 + $1.0 * $1.1 } }
    public var ecart: Double { let m = niveau; return zip(Self.grille, poids).reduce(0) { $0 + pow($1.0 - m, 2) * $1.1 }.squareRoot() }
    /// De 0 à 1 : part de l'incertitude de départ qui a été levée.
    public var confiance: Double { min(1, max(0, 1 - ecart / 500)) }
    public var termine: Bool { reponses >= Self.maximum || (reponses >= Self.minimum && ecart < 160) }
    /// Difficulté de la prochaine question : un peu sous le niveau estimé, pour rester encourageante.
    public var cible: Double { niveau - 40 }

    /// `hasard` : probabilité de réussir sans savoir (questionnaire à choix).
    public mutating func noter(difficulte d: Double, juste: Bool, hasard h: Double = 0.05) {
        for (i, n) in Self.grille.enumerated() {
            // Une étourderie reste possible : aucune réponse n'exclut un niveau.
            let p = h + (0.96 - h) / (1 + pow(10, (d - n) / 400))
            poids[i] *= juste ? p : 1 - p
        }
        poids = Self.normaliser(poids)
        reponses += 1
        if juste { justes += 1 }
    }
}
