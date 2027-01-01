import SwiftUI

/// Temps d'entraînement du jour. Des écrans imbriqués, comme une leçon dans une séance, ne comptent qu'une fois.
final class Chronometre {
    static let commun = Chronometre { m in Magasin.commun.noter { $0.minutes += m } }
    private let noter: (Double) -> Void
    private var ouverts = 0
    private var debut: Date?
    init(noter: @escaping (Double) -> Void) { self.noter = noter }

    func entrer(_ t: Date = .now) { ouverts += 1; if debut == nil { debut = t } }
    func sortir(_ t: Date = .now) { ouverts = max(0, ouverts - 1); if ouverts == 0 { arreter(t) } }
    /// L'app passe en arrière-plan : le temps s'arrête, les écrans restent ouverts.
    func suspendre(_ t: Date = .now) { arreter(t) }
    func reprendre(_ t: Date = .now) { if ouverts > 0, debut == nil { debut = t } }
    private func arreter(_ t: Date) {
        guard let d = debut else { return }
        debut = nil
        let m = min(180, t.timeIntervalSince(d) / 60)
        if m > 0.1 { noter(m) }
    }
}
extension View {
    func compterLeTemps() -> some View { onAppear { Chronometre.commun.entrer() }.onDisappear { Chronometre.commun.sortir() } }
}
