import ReglesEchecs
import SwiftUI

enum ThemeEchiquier: String, CaseIterable, Identifiable, Codable {
    case lagon, tamarin, basalte, vanille
    var id: String { rawValue }
    var nom: LocalizedStringKey {
        switch self {
        case .lagon: "Lagon"
        case .tamarin: "Tamarin"
        case .basalte: "Basalte"
        case .vanille: "Vanille"
        }
    }
    var claire: Color {
        switch self {
        case .lagon: Color(hex: 0xE4F0E8)
        case .tamarin: Color(hex: 0xF0DDBC)
        case .basalte: Color(hex: 0xD3D8DA)
        case .vanille: Color(hex: 0xFBF3DC)
        }
    }
    var foncee: Color {
        switch self {
        case .lagon: Color(hex: 0x5BA3A0)
        case .tamarin: Color(hex: 0xB57C4A)
        case .basalte: Color(hex: 0x7A868D)
        case .vanille: Color(hex: 0xC9AE74)
        }
    }
    var dernierCoup: Color { self == .vanille ? Color(hex: 0x4FA3A0) : Color(hex: 0xF2C230) }
}

enum JeuPieces: String, CaseIterable, Identifiable, Codable {
    case rhosgfx, chessnut, merida
    var id: String { rawValue }
    var nom: LocalizedStringKey {
        switch self {
        case .rhosgfx: "Terre cuite"
        case .chessnut: "Épuré"
        case .merida: "Classique"
        }
    }
    func image(_ p: Piece) -> String { "\(rawValue)-\(p.type.nom)-\(p.couleur == .blanc ? "blanc" : "noir")" }
}
