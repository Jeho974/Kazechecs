import CStockfish
import Foundation
import ReglesEchecs
import Synchronization

/// Stockfish 19 dans le processus de l'app, piloté par son API C++ (aucune redirection d'entrées/sorties).
public actor MoteurStockfish: MoteurEchecs {
    public static let nomReseau = String(cString: ke_sf_reseau())
    /// Taille exacte du réseau officiel : protège contre un fichier tronqué, que Stockfish refuserait en quittant.
    public static let tailleReseau = 98_511_183

    public nonisolated let identite = IdentiteMoteur(
        nom: "Stockfish", version: "19", reseau: MoteurStockfish.nomReseau, licence: "GPLv3",
        source: "https://github.com/official-stockfish/Stockfish")

    private let reseau: URL
    private var reglages = ReglagesMoteur()
    private let poignee = Poignee()
    /// Dernières options envoyées au moteur en mémoire.
    private var options: [String: String] = [:]

    public init(reseau: URL) { self.reseau = reseau }

    /// Pointeur natif et numéro de la recherche en cours, protégés contre les accès concurrents.
    private final class Poignee: Sendable {
        struct Etat { var adresse: UInt = 0; var generation = 0 }
        let etat = Mutex(Etat())
        var pointeur: OpaquePointer? { etat.withLock { OpaquePointer(bitPattern: $0.adresse) } }
        func definir(_ p: OpaquePointer?) { etat.withLock { $0.adresse = UInt(bitPattern: p) } }
        func retirer() -> OpaquePointer? {
            etat.withLock { let p = OpaquePointer(bitPattern: $0.adresse); $0.adresse = 0; $0.generation += 1; return p }
        }
        func nouvelleRecherche() -> Int { etat.withLock { $0.generation += 1; return $0.generation } }
        /// N'arrête que la recherche désignée, jamais une plus récente.
        func arreter(_ generation: Int?) {
            etat.withLock {
                guard let p = OpaquePointer(bitPattern: $0.adresse), generation == nil || generation == $0.generation else { return }
                ke_sf_arreter(p)
            }
        }
        deinit { if let p = pointeur { ke_sf_detruire(p) } }
    }
    private final class Contexte {
        let suite: AsyncStream<EvenementMoteur>.Continuation
        init(_ s: AsyncStream<EvenementMoteur>.Continuation) { suite = s }
    }

    public var estDemarre: Bool { poignee.pointeur != nil }

    public func demarrer() throws {
        guard poignee.pointeur == nil else { return }
        let taille = (try? FileManager.default.attributesOfItem(atPath: reseau.path)[.size] as? NSNumber)?.intValue
        guard taille == Self.tailleReseau else { throw ErreurMoteur.reseauAbsent(reseau.lastPathComponent) }
        guard let p = ke_sf_creer(reseau.path) else { throw ErreurMoteur.demarrageImpossible("Stockfish") }
        poignee.definir(p)
        options = [:]
        _ = ke_sf_option(p, "UCI_ShowWDL", "true")
        appliquer(p)
    }

    private func appliquer(_ p: OpaquePointer) {
        let coeurs = ProcessInfo.processInfo.activeProcessorCount
        var voulues = [
            "Threads": String(max(1, min(reglages.threads, coeurs))), "Hash": String(max(1, min(reglages.hachage, 1024))),
            "MultiPV": String(max(1, min(reglages.multiPV, 5))), "UCI_LimitStrength": reglages.eloLimite == nil ? "false" : "true",
        ]
        if let e = reglages.eloLimite { voulues["UCI_Elo"] = String(max(1320, min(3190, e))) }
        // Seules les options modifiées sont envoyées : « Threads » et « Hash » recréent threads et mémoire.
        for (k, v) in voulues where options[k] != v { _ = ke_sf_option(p, k, v); options[k] = v }
    }

    public func regler(_ r: ReglagesMoteur) {
        guard r != reglages else { return }
        reglages = r
        if let p = poignee.pointeur { poignee.arreter(nil); appliquer(p) }
    }

    public func nouvellePartie() {
        guard let p = poignee.pointeur else { return }
        poignee.arreter(nil)
        ke_sf_nouvelle_partie(p)
    }

    public func analyser(_ partie: Partie, limite: LimiteRecherche) throws -> AsyncStream<EvenementMoteur> {
        try demarrer()
        guard let p = poignee.pointeur else { throw ErreurMoteur.nonDemarre }
        do { try partie.position.valider() } catch { throw ErreurMoteur.positionRefusee }
        poignee.arreter(nil)
        guard ke_sf_position(p, partie.depart.fen, partie.coups.map(\.uci).joined(separator: " ")) else {
            throw ErreurMoteur.positionRefusee
        }
        let generation = poignee.nouvelleRecherche()
        let (flux, suite) = AsyncStream<EvenementMoteur>.makeStream(bufferingPolicy: .bufferingNewest(256))
        let poignee = self.poignee
        suite.onTermination = { raison in
            if case .cancelled = raison { poignee.arreter(generation) }
        }
        let contexte = Unmanaged.passRetained(Contexte(suite)).toOpaque()
        let ms = limite.duree.map { Int64($0.components.seconds) * 1000 + $0.components.attoseconds / 1_000_000_000_000_000 } ?? 0
        ke_sf_chercher(
            p, Int32(limite.profondeur ?? 0), UInt64(limite.noeuds ?? 0), ms,
            limite.coupsAutorises.map(\.uci).joined(separator: " "), contexte,
            { contexte, info in
                guard let contexte, let info = info?.pointee else { return }
                let c = Unmanaged<Contexte>.fromOpaque(contexte).takeUnretainedValue()
                let coups = String(cString: info.variante).split(separator: " ").compactMap { Coup(uci: $0) }
                let e = Evaluation(
                    centipions: Int(info.centipions), mat: info.estMat ? Int(info.mat) : nil,
                    gain: info.gain < 0 ? nil : Int(info.gain), nulle: info.nulle < 0 ? nil : Int(info.nulle),
                    perte: info.perte < 0 ? nil : Int(info.perte))
                c.suite.yield(.ligne(LigneAnalyse(
                    rang: Int(info.rang), profondeur: Int(info.profondeur), evaluation: e, coups: coups,
                    noeuds: Int(info.noeuds), noeudsParSeconde: Int(info.noeudsParSeconde),
                    duree: .milliseconds(Int(info.tempsMs)), estExacte: info.borne == 0)))
            },
            { contexte, coup, _ in
                guard let contexte else { return }
                let c = Unmanaged<Contexte>.fromOpaque(contexte).takeRetainedValue()
                c.suite.yield(.meilleurCoup(coup.flatMap { Coup(uci: String(cString: $0)) }))
                c.suite.finish()
            })
        return flux
    }

    public func arreter() { poignee.arreter(nil) }

    public func liberer() {
        if let p = poignee.retirer() { ke_sf_detruire(p) }
    }
}
