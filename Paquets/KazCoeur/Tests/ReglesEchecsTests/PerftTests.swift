import Testing
@testable import ReglesEchecs

/// Positions de référence : https://www.chessprogramming.org/Perft_Results
/// Valeurs recoupées avec `go perft` de Stockfish 19.
struct PerftTests {
    static let cas: [(String, [Int])] = [
        (Position.fenInitiale, [20, 400, 8902, 197_281, 4_865_609]),
        ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", [48, 2039, 97_862, 4_085_603]),
        ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", [14, 191, 2812, 43_238, 674_624]),
        ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", [6, 264, 9467, 422_333]),
        ("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", [44, 1486, 62_379, 2_103_487]),
        ("r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", [46, 2079, 89_890, 3_894_594]),
        // Cas délicats : prise en passant clouée, roque sous attaque, promotions.
        ("3k4/3p4/8/K1P4r/8/8/8/8 b - - 0 1", [18, 92, 1670, 10_138, 185_429, 1_134_888]),
        ("8/8/4k3/8/2p5/8/B2P1K2/8 w - - 0 1", [13, 102, 1284, 10_375, 138_886, 1_038_514]),
        ("8/8/1k6/2b5/2pP4/8/5K2/8 b - d3 0 1", [15, 126, 1928, 13_931, 206_379, 1_440_467]),
        ("5k2/8/8/8/8/8/8/4K2R w K - 0 1", [15, 66, 1198, 6399, 120_330, 661_072]),
        ("r3k2r/1b4bq/8/8/8/8/7B/R3K2R w KQkq - 0 1", [26, 1141, 27_826, 1_274_206]),
        ("2K2r2/4P3/8/8/8/8/8/3k4 w - - 0 1", [11, 133, 1442, 19_174, 266_199, 3_821_001]),
        ("8/8/1P2K3/8/2n5/1q6/8/5k2 b - - 0 1", [29, 165, 5160, 31_961, 1_004_658]),
        ("4k3/1P6/8/8/8/8/K7/8 w - - 0 1", [9, 40, 472, 2661, 38_983, 217_342]),
    ]

    @Test(arguments: cas.indices)
    func perft(_ i: Int) throws {
        let (fen, attendus) = Self.cas[i]
        let p = try Position(fen: fen)
        for (d, n) in attendus.enumerated() { #expect(p.perft(d + 1) == n, "\(fen) profondeur \(d + 1)") }
    }
    @Test func perftMiroir() throws {
        let p = try Position(fen: Self.cas[1].0).miroir
        #expect(p.perft(3) == 97_862)
    }
}
