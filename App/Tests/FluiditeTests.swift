import Foundation
import Testing
import UIKit
@testable import KazEchecs

/// L'écran doit rester vivant pendant que Stockfish calcule : mesuré dans l'app, sans l'outil d'interface.
/// La CI le lance seul, sur iPhone puis sur iPad : en parallèle, il mesurerait le travail des autres tests.
@Suite(.serialized) @MainActor struct FluiditeTests {
    /// Plus longue attente du fil principal, sondé toutes les 20 ms.
    private static func sonder() -> Task<Duration, Never> {
        Task.detached {
            var pire = Duration.zero
            while !Task.isCancelled {
                let t = ContinuousClock.now
                await MainActor.run {}
                pire = max(pire, ContinuousClock.now - t)
                try? await Task.sleep(for: .milliseconds(20))
            }
            return pire
        }
    }
    private func titres(_ v: UIView) -> [String] { ((v as? UINavigationBar)?.topItem?.title.map { [$0] } ?? []) + v.subviews.flatMap(titres) }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["MESURE_FLUIDITE"] != nil), .timeLimit(.minutes(5))) func ouvertureDeLAnalyse() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let nav = Navigateur.commun, ipad = UIDevice.current.userInterfaceIdiom == .pad
        defer { nav.analyse = []; nav.onglet = .accueil; if ipad { scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) } }
        if ipad { scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) }
        nav.onglet = .analyse
        try await Task.sleep(for: .seconds(3))
        var mesures: [Duration] = []
        for _ in 0..<(ipad ? 10 : 3) {
            let sonde = Self.sonder()
            nav.analyse = [.libre(nil)]
            try await Task.sleep(for: .seconds(3))
            #expect(scene.windows.flatMap(titres).contains("Analyse libre"), "écran d'analyse absent")
            sonde.cancel()
            mesures.append(await sonde.value)
            nav.analyse = []
            try await Task.sleep(for: .seconds(1))
        }
        let ms = mesures.map { Int($0 / .milliseconds(1)) }
        print("MESURE blocage à l'ouverture de l'analyse : \(ms) ms, taille \(scene.windows.first?.bounds.size ?? .zero)")
        // La première ouverture charge les images et le réseau de Stockfish depuis le disque. Limites larges : la machine est partagée.
        #expect(ms[0] < 15000 && ms.dropFirst().max()! < 3000, "\(ms)")
    }
}
