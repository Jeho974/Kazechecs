import Foundation

/// Classement Glicko-2 (Mark Glickman, domaine public), mis à jour après chaque puzzle.
public struct Glicko2: Sendable, Codable, Hashable {
    public var classement: Double
    /// Écart type : l'incertitude sur le classement.
    public var deviation: Double
    public var volatilite: Double

    public init(classement: Double = 1000, deviation: Double = 350, volatilite: Double = 0.06) {
        self.classement = classement; self.deviation = deviation; self.volatilite = volatilite
    }
    static let echelle = 173.7178
    static let tau = 0.5
    /// Un classement n'est plus provisoire quand son incertitude passe sous 110.
    public var estProvisoire: Bool { deviation > 110 }
    /// Valeurs plausibles, contrôlées à la lecture d'une sauvegarde.
    public var estValide: Bool { (0...4000).contains(classement) && (0.0...350.5).contains(deviation) && deviation > 0 && (0.0...1.0).contains(volatilite) && volatilite > 0 }

    public struct Resultat: Sendable { 
        public var classement: Double, deviation: Double, score: Double
        public init(classement: Double, deviation: Double, score: Double) { self.classement = classement; self.deviation = deviation; self.score = score }
    }

    /// Nouvelle valeur après une période contenant ces résultats (score 0…1).
    public func apres(_ resultats: [Resultat]) -> Glicko2 {
        let phi = deviation / Self.echelle, mu = (classement - 1500) / Self.echelle
        guard !resultats.isEmpty else {
            return Glicko2(classement: classement, deviation: min(350, (phi * phi + volatilite * volatilite).squareRoot() * Self.echelle), volatilite: volatilite)
        }
        var inverseV = 0.0, somme = 0.0
        for r in resultats {
            let pj = r.deviation / Self.echelle, mj = (r.classement - 1500) / Self.echelle
            let g = 1 / (1 + 3 * pj * pj / (.pi * .pi)).squareRoot()
            let e = 1 / (1 + exp(-g * (mu - mj)))
            inverseV += g * g * e * (1 - e)
            somme += g * (r.score - e)
        }
        let v = 1 / inverseV, delta = v * somme
        // Volatilité : méthode d'Illinois, comme dans l'article de référence.
        let a = log(volatilite * volatilite), t2 = Self.tau * Self.tau
        func f(_ x: Double) -> Double {
            let ex = exp(x), d = phi * phi + v + ex
            return ex * (delta * delta - phi * phi - v - ex) / (2 * d * d) - (x - a) / t2
        }
        var A = a, B: Double
        if delta * delta > phi * phi + v { B = log(delta * delta - phi * phi - v) } else {
            var k = 1.0
            while f(a - k * Self.tau) < 0 { k += 1 }
            B = a - k * Self.tau
        }
        var fA = f(A), fB = f(B), tours = 0
        while abs(B - A) > 1e-6, tours < 100 {
            let C = A + (A - B) * fA / (fB - fA), fC = f(C)
            if fC * fB <= 0 { A = B; fA = fB } else { fA /= 2 }
            B = C; fB = fC; tours += 1
        }
        let sigma = exp(A / 2)
        let etoile = (phi * phi + sigma * sigma).squareRoot()
        let p = 1 / (1 / (etoile * etoile) + 1 / v).squareRoot()
        return Glicko2(classement: (mu + p * p * somme) * Self.echelle + 1500, deviation: max(45, min(350, p * Self.echelle)), volatilite: sigma)
    }
    public func apres(puzzle: Int, reussi: Bool) -> Glicko2 {
        var g = apres([Resultat(classement: Double(puzzle), deviation: 80, score: reussi ? 1 : 0)])
        g.classement = min(max(g.classement, 100), 3200)
        return g
    }
}
