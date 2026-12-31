import Foundation
import ReglesEchecs

/// Ce qu'un joueur humain d'un niveau donné jouerait dans une position.
public struct PredictionMaia: Sendable {
    public struct Candidat: Sendable, Hashable {
        public var coup: Coup
        public var probabilite: Double
        public init(coup: Coup, probabilite: Double) { self.coup = coup; self.probabilite = probabilite }
    }
    /// Coups légaux, du plus probable au moins probable.
    public var candidats: [Candidat]
    /// Issue attendue d'une partie humaine, pour le joueur au trait.
    public var gain: Double, nulle: Double, perte: Double

    public init(candidats: [Candidat], gain: Double, nulle: Double, perte: Double) {
        self.candidats = candidats; self.gain = gain; self.nulle = nulle; self.perte = perte
    }
    public func probabilite(_ c: Coup) -> Double { candidats.first { $0.coup == c }?.probabilite ?? 0 }

    init(logitsCoups: (Int) -> Float, logitsIssue: [Float], position p: Position) {
        let legaux = p.coupsLegaux()
        let l = legaux.map { Double(logitsCoups(EncodageMaia.indice($0, trait: p.trait))) }
        candidats = zip(legaux, Self.softmax(l)).map { Candidat(coup: $0, probabilite: $1) }
            .sorted { $0.probabilite > $1.probabilite }
        let v = Self.softmax(logitsIssue.map(Double.init))
        perte = v[0]; nulle = v[1]; gain = v[2]
    }
    static func softmax(_ l: [Double]) -> [Double] {
        guard let m = l.max() else { return [] }
        let e = l.map { exp($0 - m) }, s = e.reduce(0, +)
        return e.map { $0 / s }
    }

    /// Tire un coup au sort selon les probabilités.
    /// - temperature: < 1 rend le jeu plus régulier, > 1 plus fantaisiste ; 0 choisit toujours le plus probable.
    /// - seuil: écarte les coups dont la probabilité est inférieure à cette fraction du meilleur.
    public func tirer(temperature: Double = 1, seuil: Double = 0.02, poids: (Coup) -> Double = { _ in 1 },
                      hasard: inout some RandomNumberGenerator) -> Coup? {
        guard let premier = candidats.first else { return nil }
        if temperature <= 0 { return premier.coup }
        let gardes = candidats.filter { $0.probabilite >= premier.probabilite * seuil }
        let w = gardes.map { pow($0.probabilite, 1 / temperature) * max(0, poids($0.coup)) }
        let total = w.reduce(0, +)
        guard total > 0 else { return premier.coup }
        var r = Double.random(in: 0..<total, using: &hasard)
        for (g, x) in zip(gardes, w) { r -= x; if r < 0 { return g.coup } }
        return gardes.last?.coup
    }
}

/// Source de prédictions humaines : Maia-3 sur l'appareil, ou un double dans les tests.
public protocol PredicteurHumain: Sendable {
    func predire(_ partie: Partie, elo: Int, eloAdverse: Int) async throws -> PredictionMaia
}
