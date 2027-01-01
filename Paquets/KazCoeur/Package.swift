// swift-tools-version: 6.2
import PackageDescription

// Options de compilation de Stockfish. Les appareils sous iOS 26 (A13 et plus récents) et tous les Mac Apple Silicon
// disposent des instructions NEON « dot product » : mêmes réglages que la cible officielle `apple-silicon`.
let apple: [Platform] = [.iOS, .macOS]
let reglagesStockfish: [CXXSetting] = [
    .headerSearchPath("stockfish"),
    .define("KAZECHECS_MEMOIRE_LOCALE"),
    .define("NNUE_EMBEDDING_OFF"),
    .define("NDEBUG"),
    .define("IS_64BIT"),
    .define("USE_PTHREADS"),
    .define("USE_POPCNT"),
    .define("USE_NEON", to: "8", .when(platforms: apple)),
    .define("USE_NEON_DOTPROD", .when(platforms: apple)),
    .unsafeFlags(["-O3", "-fno-exceptions", "-march=armv8.2-a+dotprod"], .when(platforms: apple)),
    // Poste de développement Linux (tests des contenus uniquement).
    .define("USE_SSE2", .when(platforms: [.linux])),
    .define("USE_SSSE3", .when(platforms: [.linux])),
    .define("USE_SSE41", .when(platforms: [.linux])),
    .define("USE_AVX2", .when(platforms: [.linux])),
    .unsafeFlags(["-O3", "-fno-exceptions", "-mavx2", "-mbmi", "-mpopcnt"], .when(platforms: [.linux])),
]

let package = Package(
    name: "KazCoeur",
    defaultLocalization: "fr",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "ReglesEchecs", targets: ["ReglesEchecs"]),
        .library(name: "Moteurs", targets: ["Moteurs"]),
        .library(name: "Coach", targets: ["Coach"]),
        .library(name: "Contenus", targets: ["Contenus"]),
        .library(name: "Progression", targets: ["Progression"]),
    ],
    targets: [
        .target(name: "ReglesEchecs"),
        .target(
            name: "CStockfish",
            exclude: ["MODIFICATIONS.md", "stockfish/AUTHORS", "stockfish/Copying.txt", "stockfish/incbin/UNLICENCE"],
            cxxSettings: reglagesStockfish,
            linkerSettings: [.linkedLibrary("c++", .when(platforms: apple)), .linkedLibrary("stdc++", .when(platforms: [.linux]))]),
        .target(name: "Moteurs", dependencies: ["CStockfish", "ReglesEchecs"]),
        .target(name: "Coach", dependencies: ["Moteurs", "ReglesEchecs"]),
        .systemLibrary(name: "CSQLite"),
        .target(name: "Contenus", dependencies: ["CSQLite", "ReglesEchecs"], resources: [.copy("Ressources")]),
        .target(name: "Progression"),
        .testTarget(name: "ContenusTests", dependencies: ["Contenus"]),
        .testTarget(name: "ProgressionTests", dependencies: ["Progression"]),
        .testTarget(name: "CoachTests", dependencies: ["Coach"]),
        .testTarget(name: "ReglesEchecsTests", dependencies: ["ReglesEchecs"], resources: [.copy("Ressources")]),
        .testTarget(name: "MoteursTests", dependencies: ["Moteurs", "Coach"], resources: [.copy("Ressources")]),
    ],
    cxxLanguageStandard: .cxx20
)
