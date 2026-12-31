import Foundation
import Moteurs

/// Point d'accès unique aux moteurs : un seul moteur lourd reste chargé à la fois.
actor Regie {
    static let commune = Regie()
    let stockfish: MoteurStockfish

    init() {
        let b = Bundle.main
        stockfish = MoteurStockfish(reseau: b.bundleURL.appending(path: "Reseaux/\(MoteurStockfish.nomReseau)"))
    }
}
