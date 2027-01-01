import Coach
import Contenus
import Progression

/// Ce qui permet de travailler un point : leçons et thèmes de puzzles.
struct Conseil {
    var lecons: [String]
    var themes: [String]

    /// Première leçon ouverte et pas encore faite ; à défaut, la moins bien réussie.
    var lecon: Lecon? {
        let l = lecons.compactMap { Contenus.lecon($0) }, faites = Magasin.commun.lecons
        return l.first { faites[$0.id] == nil && Parcours.ouvert($0.niveau) } ?? l.filter { faites[$0.id] != nil }.min { faites[$0.id]!.score < faites[$1.id]!.score } ?? l.first
    }
    /// Thème le moins bien réussi parmi ceux déjà essayés ; à défaut, le premier.
    var theme: String? {
        let b = Dictionary(Magasin.commun.bilansThemes.map { ($0.theme, $0) }) { a, _ in a }
        return themes.filter { (b[$0]?.total ?? 0) >= 4 }.min { b[$0]!.taux < b[$1]!.taux } ?? themes.first
    }
    var cible: CibleTravail { CibleTravail(theme: theme, lecon: lecon.flatMap { Magasin.commun.lecons[$0.id] == nil && Parcours.ouvert($0.niveau) ? $0.id : nil }) }

    static func pour(_ f: Faiblesse) -> Conseil {
        switch f {
        case .pieceEnPrise: .init(lecons: ["non-defendues", "compter"], themes: ["hangingPiece", "trappedPiece"])
        case .fourchette: .init(lecons: ["fourchette", "fourchette-cavalier"], themes: ["fork"])
        case .clouage: .init(lecons: ["clouage", "exploiter-clouage"], themes: ["pin"])
        case .enfilade: .init(lecons: ["enfilade"], themes: ["skewer"])
        case .decouverte: .init(lecons: ["decouverte", "echec-double"], themes: ["discoveredAttack", "discoveredCheck"])
        case .matManque: .init(lecons: ["mat", "couloir", "mats-types"], themes: ["mateIn1", "mateIn2", "mateIn3"])
        case .menaceIgnoree: .init(lecons: ["menaces", "defense"], themes: ["defensiveMove"])
        case .echangeDefavorable: .init(lecons: ["echanges", "compter"], themes: ["capturingDefender", "hangingPiece"])
        case .developpement: .init(lecons: ["developpement", "centre"], themes: ["opening"])
        case .roiExpose: .init(lecons: ["coups-speciaux", "roi-centre", "affaiblir-roque"], themes: ["exposedKing", "kingsideAttack"])
        case .dameSortie: .init(lecons: ["developpement", "berger"], themes: ["opening"])
        case .structure: .init(lecons: ["pion-isole", "pions-doubles", "pion-arriere"], themes: ["pawnEndgame"])
        case .finale: .init(lecons: ["opposition", "carre", "zugzwang"], themes: ["endgame", "pawnEndgame", "rookEndgame"])
        case .avantagePerdu: .init(lecons: ["transformer", "echanges"], themes: ["advancedPawn", "endgame"])
        case .tempsPresse: .init(lecons: ["candidats"], themes: ["mateIn1", "hangingPiece"])
        case .prophylaxie: .init(lecons: ["prophylaxie", "menaces"], themes: ["defensiveMove", "quietMove"])
        }
    }
    static func pour(_ c: Competence) -> Conseil {
        switch c {
        case .vision: pour(.pieceEnPrise)
        case .developpement: pour(Faiblesse.developpement)
        case .centre: .init(lecons: ["centre", "colonne-ouverte"], themes: ["opening"])
        case .roi: pour(.roiExpose)
        case .tactique: .init(lecons: ["fourchette", "clouage", "deviation"], themes: ["fork", "pin", "deflection"])
        case .calcul: .init(lecons: ["calcul", "candidats", "calcul-long"], themes: ["mateIn3", "quietMove", "sacrifice"])
        case .defense: .init(lecons: ["defense", "menaces"], themes: ["defensiveMove"])
        case .attaque: .init(lecons: ["affaiblir-roque", "sacrifice-h7", "mats-types"], themes: ["kingsideAttack", "mateIn2"])
        case .positionnement: .init(lecons: ["avant-poste", "plan", "bon-mauvais-fou"], themes: ["quietMove"])
        case .pions: .init(lecons: ["pion-isole", "pion-passe", "majorite"], themes: ["advancedPawn", "pawnEndgame"])
        case .temps: pour(.tempsPresse)
        case .ouvertures: .init(lecons: ["centre", "developpement", "repertoire"], themes: ["opening"])
        case .milieu: .init(lecons: ["plan", "candidats"], themes: ["middlegame"])
        case .finales: pour(.finale)
        case .conversion: pour(.avantagePerdu)
        case .menaces: pour(.menaceIgnoree)
        case .precision: .init(lecons: ["candidats", "calcul"], themes: ["middlegame"])
        }
    }
}
