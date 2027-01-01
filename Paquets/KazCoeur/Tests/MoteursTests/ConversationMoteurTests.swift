import Coach
import Foundation
import Moteurs
import ReglesEchecs
import Testing

/// Le coach conversationnel avec le vrai Stockfish : tout ce qu'il cite doit être légal et rejouable.
@Suite(.serialized, .enabled(if: dossierReseaux != nil, "KAZECHECS_RESEAUX non défini"))
struct ConversationMoteurTests {
    @Test(.timeLimit(.minutes(5))) func reponsesVerifiables() async throws {
        let m = MoteurStockfish(reseau: reseauStockfish!), affiche = ProcessInfo.processInfo.environment["AFFICHER"] != nil
        await m.regler(.init(threads: 1, hachage: 32, multiPV: 3))
        let fens = [
            "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            "r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4",
            "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4",
            "r2q1rk1/ppp2ppp/2np1n2/2b1p1B1/2B1P1b1/2NP1N2/PPP2PPP/R2Q1RK1 b - - 0 8",
            "8/5k2/8/8/3K4/3P4/8/8 w - - 0 1", "1K1k4/1P6/8/8/8/8/r7/2R5 w - - 0 1",
            "4r1k1/8/8/3p4/8/2N5/8/4K3 w - - 0 1", "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",
            "8/P7/8/8/8/2k5/8/K7 w - - 0 1", "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1",
        ]
        for f in fens {
            let p = try Position(fen: f)
            for camp in [p.trait, p.trait.adverse] {
                let x = ContexteConversation(position: p, camp: camp, niveau: .avance)
                let coups = p.coupsLegaux().prefix(4).map { "Que vaut \(Notation.san($0, dans: p)) ?" }, prises = p.pieces.filter { $0.1.couleur != camp && $0.1.type != .roi }.prefix(4).map { "Puis-je prendre en \($0.0.nom) ?" }
                for q in Conversation.suggestions(x) + coups + prises + ["Pourquoi Stockfish recommande ce coup ?"] {
                    let d = Comprehension.lire(q, dans: p)
                    var faits = FaitsMoteur()
                    switch Conversation.besoin(d, x) {
                    case .rien: break
                    case .lignes: faits.lignes = try await m.resultat(p, limite: .noeuds(20_000)).lignes
                    case .lignesEt(let c):
                        #expect(p.estLegal(c))
                        faits.lignes = try await m.resultat(p, limite: .noeuds(20_000)).lignes
                        if !p.apres(c).coupsLegaux().isEmpty { faits.apres = try await m.resultat(p.apres(c), limite: .noeuds(20_000)).premiere }
                    }
                    let r = Conversation.repondre(d, x, faits: faits)
                    if affiche { print("[\(f)] \(camp.nom) — \(q)\n   \(r.texte)\n   + \(r.detail ?? "–") (\(r.source.nom))") }
                    #expect(d.intention != .inconnue && !r.texte.isEmpty, "\(q)")
                    if case .limite = r.source { #expect([.defauts, .ouverture].contains(d.intention), "\(q) : \(r.texte)") }
                    // La variante se rejoue coup par coup.
                    var g = r.depart
                    for c in r.variante { #expect(g.estLegal(c), "\(q)"); guard g.estLegal(c) else { break }; g = g.apres(c) }
                    for c in r.actions { if case .reviser(let b) = c { #expect(r.depart.estLegal(b)) } }
                    #expect(!r.texte.contains("  ") && ".!?".contains(r.texte.last!), "\(r.texte)")
                }
            }
        }
    }
}
