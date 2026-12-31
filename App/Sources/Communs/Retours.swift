import AVFoundation
import ReglesEchecs
import UIKit

/// Sons originaux et vibrations.
enum Retour: String, CaseIterable {
    case coup, prise, roque, echec, promotion, debut, victoire, defaite, nulle, juste, faux, temps, badge
}

final class Retours {
    static let commun = Retours()
    private var lecteurs: [Retour: AVAudioPlayer] = [:]
    private let leger = UIImpactFeedbackGenerator(style: .light)
    private let ferme = UIImpactFeedbackGenerator(style: .rigid)
    private let avis = UINotificationFeedbackGenerator()

    private init() {
        // `ambient` : respecte le mode silencieux et n'interrompt pas la musique.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        for r in Retour.allCases {
            if let u = Bundle.main.url(forResource: r.rawValue, withExtension: "wav"), let l = try? AVAudioPlayer(contentsOf: u) {
                l.prepareToPlay(); lecteurs[r] = l
            }
        }
    }
    func jouer(_ r: Retour) {
        if Reglages.commun.sons, let l = lecteurs[r] { l.currentTime = 0; l.play() }
        guard Reglages.commun.vibrations else { return }
        switch r {
        case .coup, .roque, .debut, .temps: leger.impactOccurred()
        case .prise, .echec, .promotion: ferme.impactOccurred()
        case .victoire, .juste, .badge: avis.notificationOccurred(.success)
        case .faux: avis.notificationOccurred(.error)
        case .defaite, .nulle: avis.notificationOccurred(.warning)
        }
    }
    /// Son adapté au coup joué dans `p`.
    func jouer(_ c: Coup, dans p: Position) {
        if p.apres(c).echec { jouer(.echec) }
        else if c.promotion != nil { jouer(.promotion) }
        else if p.estRoque(c) { jouer(.roque) }
        else if p.pieceCapturee(par: c) != nil { jouer(.prise) }
        else { jouer(.coup) }
    }
}
