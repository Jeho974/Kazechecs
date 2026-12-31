import Foundation
import ReglesEchecs

/// Choisit les coups d'un adversaire en combinant répertoire, style et moteur.
public struct Joueur: Sendable {
    public struct Decision: Sendable { public var coup: Coup; public var reflexion: Duration }

    let humain: any PredicteurHumain
    let stockfish: any MoteurEchecs
    let reglages: ReglagesMoteur
    public init(humain: any PredicteurHumain, stockfish: any MoteurEchecs, reglages: ReglagesMoteur = .init()) {
        self.humain = humain; self.stockfish = stockfish; self.reglages = reglages
    }

    public func decider(_ a: Adversaire, _ g: Partie, eloJoueur: Int, restant: Duration? = nil, increment: Duration = .zero) async throws -> Decision {
        var h = SystemRandomNumberGenerator()
        let legaux = g.position.coupsLegaux()
        guard !legaux.isEmpty else { throw ErreurMoteur.aucunCoup }
        func pause(_ evidence: Double, forcee: Bool = false) -> Duration {
            Reflexion.duree(numeroCoup: g.position.numeroCoup, evidence: evidence, restant: restant, increment: increment, forcee: forcee, hasard: &h)
        }
        if let c = a.coupDeRepertoire(g, hasard: &h) { return Decision(coup: c, reflexion: pause(1)) }
        switch a.cerveau {
        case .maia(let elo):
            if legaux.count == 1 { return Decision(coup: legaux[0], reflexion: pause(1, forcee: true)) }
            let p = try await humain.predire(g, elo: elo, eloAdverse: eloJoueur)
            let c = p.tirer(temperature: a.style.fantaisie, poids: { a.style.poids($0, dans: g.position) }, hasard: &h) ?? legaux[0]
            return Decision(coup: c, reflexion: pause(p.candidats[0].probabilite))
        case .stockfish(let n):
            var r = reglages
            r.eloLimite = n.elo; r.multiPV = 1
            try await stockfish.regler(r)
            var l = LimiteRecherche(noeuds: n.noeuds)
            let max: Duration = restant.map { $0 / 30 + increment / 2 } ?? .seconds(3)
            l.duree = min(max, .seconds(5))
            let debut = ContinuousClock.now
            guard let c = try await stockfish.resultat(g, limite: l).meilleur else { throw ErreurMoteur.aucunCoup }
            let voulu = pause(0.7, forcee: legaux.count == 1), ecoule = ContinuousClock.now - debut
            return Decision(coup: c, reflexion: voulu > ecoule ? voulu - ecoule : .zero)
        }
    }
}
