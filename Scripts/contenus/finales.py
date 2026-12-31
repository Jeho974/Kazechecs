"""Finales à jouer contre Stockfish. L'objectif théorique de chaque position est contrôlé en CI."""


def F(id, nom, famille, fen, objectif, but, methode, coups, lecon=None, theorique=False):
    return dict(id=id, nom=nom, famille=famille, fen=fen, objectif=objectif, but=but, methode=methode, coupsMax=coups, **({"lecon": lecon} if lecon else {}), **({"theorique": True} if theorique else {}))


M, P, T = "Mats élémentaires", "Finales de pions", "Finales de tours"
FINALES = [
 F("rd", "Roi et dame", M, "8/8/8/3k4/8/8/8/Q3K3 w - - 0 1", "mat", "Mate le roi seul.",
   ["Place la dame à un saut de cavalier du roi adverse.", "Suis ses déplacements : il recule seul jusqu'au bord.", "Au bord, laisse-lui deux cases, amène ton roi, puis mate."], 30, "mat-dame"),
 F("rt", "Roi et tour", M, "8/8/8/4k3/8/8/8/R3K3 w - - 0 1", "mat", "Mate le roi seul.",
   ["Coupe le roi avec la tour.", "Approche ton roi jusqu'au face-à-face.", "Donne échec sur le côté quand les rois sont opposés, et recommence."], 40, "mat-tour"),
 F("deux-tours", "Deux tours", M, "8/8/3k4/8/8/8/R7/1R4K1 w - - 0 1", "mat", "Mate en escalier.",
   ["Une tour garde une rangée, l'autre donne échec sur la suivante.", "Si le roi s'approche, change la tour de côté."], 20, "escalier"),
 F("deux-fous", "Deux fous", M, "8/8/8/4k3/8/8/8/2B1KB2 w - - 0 1", "mat", "Mate en moins de cinquante coups.",
   ["Place les fous côte à côte : ils dressent un mur de deux diagonales.", "Ton roi avance et réduit l'espace.", "Le mat se donne dans un coin, n'importe lequel. Attention au pat."], 50),
 F("fou-cavalier", "Fou et cavalier", M, "8/8/8/4k3/8/8/8/2B1K1N1 w - - 0 1", "mat", "Mate en moins de cinquante coups.",
   ["Le mat n'est possible que dans un coin de la couleur du fou.", "Repousse d'abord le roi au bord, avec les trois pièces.", "Il fuira vers le mauvais coin. Chasse-le vers le bon grâce à la manœuvre en W du cavalier : par exemple f7, e5, d7, c5, b7.", "Garde ton roi à proximité, à un saut de cavalier du roi adverse."], 50, theorique=True),
 F("opposition-gain", "L'opposition, côté gain", P, "8/3k4/8/3K4/8/3P4/8/8 w - - 0 1", "promotion", "Fais passer ton pion.",
   ["Avance le roi avant le pion.", "Garde un coup de pion en réserve pour reprendre l'opposition.", "Roi en sixième devant son pion : c'est gagné."], 30, "opposition"),
 F("opposition-nulle", "L'opposition, côté défense", P, "8/8/4k3/8/3PK3/8/8/8 b - - 0 1", "nulle", "Tiens la nulle avec les Noirs.",
   ["Reste devant le pion.", "Si tu dois reculer, recule tout droit.", "Reprends l'opposition dès que le roi blanc avance."], 30, "opposition"),
 F("carre", "La règle du carré", P, "8/8/8/5k2/P7/8/8/7K b - - 0 1", "nulle", "Rattrape le pion avec les Noirs.",
   ["Le carré va du pion à sa case de promotion.", "Entre dedans tout de suite."], 15, "carre"),
 F("majorite", "La majorité éloignée", P, "8/5kpp/8/8/8/8/P4KPP/8 w - - 0 1", "promotion", "Utilise ton pion éloigné.",
   ["Le pion a sert d'appât : il attire le roi noir.", "Pendant ce temps, ton roi va manger les pions de l'autre aile."], 45, "majorite"),
 F("lucena", "Lucena : le pont", T, "1K1k4/1P6/8/8/8/8/r7/2R5 w - - 0 1", "promotion", "Fais passer ton pion.",
   ["Chasse le roi noir d'une colonne avec la tour.", "Amène la tour sur la quatrième rangée.", "Sors le roi, puis interpose la tour quand il atteint la cinquième."], 30, "lucena"),
 F("philidor", "Philidor : la barrière", T, "4k3/8/r7/3KP3/8/8/8/7R b - - 0 1", "nulle", "Tiens la nulle avec les Noirs.",
   ["La tour reste sur la sixième rangée.", "Quand le pion y arrive, elle passe derrière et donne des échecs."], 30, "philidor"),
 F("vancura", "Vancura : l'attaque latérale", T, "R7/6k1/P4r2/8/8/8/4K3/8 b - - 0 1", "nulle", "Tiens la nulle avec les Noirs.",
   ["Attaque le pion par le côté, sur la sixième rangée.", "Garde ton roi en g7 ou h7.", "Donne des échecs latéraux quand le roi blanc approche."], 30, "vancura"),
 F("dame-pion", "Dame contre pion en septième", "Finales de dames", "8/8/8/8/3Q4/8/3pk3/6K1 w - - 0 1", "mat", "Arrête le pion, puis mate.",
   ["Approche la dame par des échecs et des clouages.", "Quand le roi se place devant son pion, avance ton roi d'un pas.", "Recommence jusqu'à prendre le pion."], 50, "dame-contre-pion"),
 F("dame-tour", "Dame contre tour", "Finales de dames", "8/8/8/3k4/3r4/8/8/3QK3 w - - 0 1", "gain", "Gagne la tour ou mate.",
   ["Cherche les échecs qui attaquent aussi la tour.", "Repousse le roi vers le bord.", "Quand roi et tour doivent se séparer, une fourchette apparaît."], 50, theorique=True),
]
