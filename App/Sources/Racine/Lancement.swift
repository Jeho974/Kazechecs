import Darwin
import Foundation

/// Durée réelle du dernier lancement, du démarrage du processus à l'affichage de l'accueil. Rien n'est envoyé.
@MainActor enum Lancement {
    /// Instant où le code de l'app démarre, et durée déjà passée dans iOS à ce moment.
    private static var debut = ContinuousClock.now
    private static var avant = 0.0
    private(set) static var total: Double?
    /// Part prise par la lecture de la progression.
    static var progression = 0.0

    static func commencer() {
        debut = .now
        // iOS peut préparer l'app longtemps avant que l'icône soit touchée : cette attente ne compte pas.
        avant = ProcessInfo.processInfo.environment["ActivePrewarm"] == "1" ? 0 : ageDuProcessus ?? 0
    }
    static func afficher() { if total == nil { total = avant + secondes(depuis: debut) } }
    static func secondes(depuis t: ContinuousClock.Instant) -> Double { let d = (ContinuousClock.now - t).components; return Double(d.seconds) + Double(d.attoseconds) / 1e18 }

    private static var ageDuProcessus: Double? {
        var i = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride, m = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&m, UInt32(m.count), &i, &n, nil, 0) == 0 else { return nil }
        let t = i.kp_proc.p_un.__p_starttime, a = Date.now.timeIntervalSince1970 - Double(t.tv_sec) - Double(t.tv_usec) / 1e6
        return (0..<120).contains(a) ? a : nil
    }
}
