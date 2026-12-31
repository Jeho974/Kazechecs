"""Ouvertures : idées, plans des deux camps, lignes à retenir et pièges. Coups écrits en notation internationale, convertis en UCI."""
import chess


def L(nom, coups, notes, piege=None):
    b, r = chess.Board(), []
    for s in coups.split():
        if s[0].isdigit() and s.endswith("."): continue
        r.append(b.parse_san(s).uci()); b.push_san(s)
    d = dict(nom=nom, coups=r, notes={str(k): v for k, v in notes.items()})
    assert all(1 <= k <= len(r) for k in notes), nom
    if piege: d["piege"] = piege
    return d


def O(id, nom, famille, camp, eco, idee, blancs, noirs, lignes):
    """`camp` : couleur de celui qui choisit l'ouverture, et que l'on entraîne."""
    return dict(id=id, nom=nom, famille=famille, camp=camp, eco=eco, idee=idee, planBlancs=blancs, planNoirs=noirs, lignes=lignes)


OUV, SO, FE, SF, FL = "Jeux ouverts (1. e4 e5)", "Jeux semi-ouverts (1. e4)", "Jeux fermés (1. d4 d5)", "Défenses indiennes (1. d4 Cf6)", "Ouvertures de flanc"
# Les notes sont indexées par numéro de demi-coup, en partant de 1.
OUVERTURES = [
 O("italienne", "Partie italienne", OUV, "blanc", "C50-C54", "Développement rapide et pression sur f7. L'ouverture idéale pour apprendre.",
   ["Préparer d4 avec c3.", "Mettre le roi à l'abri, puis manœuvrer le cavalier b1 vers g3 par d2 et f1.", "Garder le fou c4 en le repliant sur b3 ou a2."],
   ["Égaliser au centre par d6 puis d5 au bon moment.", "Échanger le fou c4 avec Fe6.", "Contre-attaquer e4."],
   [L("Giuoco Pianissimo", "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 O-O a6 Re1 O-O", {5: "Le fou vise f7.", 7: "c3 prépare d4.", 9: "d3 : jeu calme, on garde la tension.", 12: "a6 donne une retraite au fou en a7."}),
    L("Attaque au centre", "e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4 exd4 cxd4 Bb4+ Bd2 Bxd2+ Nbxd2 d5", {9: "Les Blancs prennent tout le centre.", 12: "L'échec est nécessaire.", 16: "La riposte clé : ne laisse jamais ce centre avancer."}),
    L("Deux cavaliers", "e4 e5 Nf3 Nc6 Bc4 Nf6 Ng5 d5 exd5 Na5 Bb5+ c6 dxc6 bxc6", {7: "Attaque directe de f7.", 8: "La seule bonne défense.", 10: "Cxd5 est jouable mais très risqué.", 14: "Les Noirs ont un pion de moins, et l'initiative."}),
    L("L'attaque Fegatello", "e4 e5 Nf3 Nc6 Bc4 Nf6 Ng5 d5 exd5 Nxd5 Nxf7 Kxf7 Qf3+ Ke6 Nc3", {10: "Naturel, mais dangereux.", 11: "Le sacrifice attire le roi.", 13: "Échec et attaque de d5.", 15: "Le roi noir est au milieu de l'échiquier."})]),
 O("espagnole", "Partie espagnole", OUV, "blanc", "C60-C99", "Le fou en b5 attaque le défenseur de e5. Une pression de longue durée, jouée au plus haut niveau depuis des siècles.",
   ["Construire le centre avec c3 et d4.", "Manœuvrer Cb1-d2-f1-g3 vers le roi.", "Jouer a4 pour attaquer l'aile dame noire."],
   ["Chasser le fou par a6 et b5.", "Tenir e5, puis jouer Ca5 et c5.", "Avec l'attaque Marshall, offrir un pion pour l'initiative."],
   [L("Variante fermée", "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O h3", {5: "Le fou met la pression sur c6.", 6: "On lui pose la question.", 9: "e4 n'est pas vraiment en prise : la tour récupère le pion.", 17: "h3 empêche Fg4 avant de jouer d4."}),
    L("Variante d'échange", "e4 e5 Nf3 Nc6 Bb5 a6 Bxc6 dxc6 O-O f6 d4 exd4 Nxd4 c5", {7: "Structure contre paire de fous.", 10: "Solide, et e5 est défendu.", 14: "Les Noirs acceptent la finale et comptent sur leurs fous."}),
    L("Défense berlinoise", "e4 e5 Nf3 Nc6 Bb5 Nf6 O-O Nxe4 d4 Nd6 Bxc6 dxc6 dxe5 Nf5 Qxd8+ Kxd8", {6: "Le « mur de Berlin ».", 16: "Sans dames, le roi noir ne risque presque rien."}),
    L("Piège : l'arche de Noé", "e4 e5 Nf3 Nc6 Bb5 a6 Ba4 d6 d4 b5 Bb3 Nxd4 Nxd4 exd4 Qxd4 c5 Qd5 Be6 Qc6+ Bd7 Qd5 c4", {15: "L'erreur : la dame prend sans réfléchir.", 16: "Elle doit fuir.", 22: "Le fou b3 est enfermé par les pions."}, "noirs")]),
 O("ecossaise", "Partie écossaise", OUV, "blanc", "C44-C45", "Les Blancs ouvrent le centre dès le troisième coup : jeu clair et pièces actives.",
   ["Profiter de l'espace et de la case e4.", "Développer vite, roquer des deux côtés selon le cas."],
   ["Attaquer d4 ou e4 sans tarder.", "Utiliser Fc5 et Df6 pour gagner des temps."],
   [L("Variante classique", "e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Bc5 Be3 Qf6 c3 Nge7 Bc4 O-O O-O", {5: "On ouvre tout de suite.", 8: "Les Noirs attaquent d4.", 10: "La dame ajoute un attaquant.", 11: "Et les Blancs un défenseur."}),
    L("Variante Mieses", "e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nxc6 bxc6 e5 Qe7 Qe2 Nd5 c4", {11: "Le pion chasse le cavalier.", 12: "Il est attaqué à son tour.", 15: "Une position déséquilibrée et riche."})]),
 O("gambit-roi", "Gambit du roi", OUV, "blanc", "C30-C39", "Un pion pour le centre et la colonne f. Romantique, risqué, très instructif.",
   ["Ouvrir la colonne f vers f7.", "Occuper le centre avec d4.", "Développer vite, sans craindre les sacrifices."],
   ["Accepter et rendre le pion au bon moment.", "Frapper au centre par d5."],
   [L("Gambit accepté", "e4 e5 f4 exf4 Nf3 d5 exd5 Nf6 Bb5+ c6 dxc6 Nxc6 d4", {3: "L'offre.", 5: "Cf3 empêche l'échec en h4.", 6: "Les Noirs rendent le pion pour se développer.", 13: "Les Blancs veulent reprendre f4."}),
    L("Contre-gambit Falkbeer", "e4 e5 f4 d5 exd5 e4 d3 Nf6 dxe4 Nxe4 Nf3 Bc5", {4: "Répondre à un gambit par un autre.", 6: "Le pion gêne le développement blanc.", 7: "Il faut l'attaquer aussitôt."}),
    L("L'erreur à éviter : l'échec en h4", "e4 e5 f4 exf4 d4 Qh4+ Ke2 d5", {5: "Trop pressé : la diagonale e1-h4 est ouverte.", 6: "Le roi doit bouger.", 8: "Les Noirs attaquent un roi au centre."})]),
 O("petrov", "Défense russe", OUV, "noir", "C42-C43", "Au lieu de défendre e5, les Noirs attaquent e4. Symétrique et très solide.",
   ["Profiter du petit temps d'avance.", "Jouer c4 pour contester d5."],
   ["Tenir e4 avec d5.", "Échanger les pièces et égaliser."],
   [L("Ligne principale", "e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4 d4 d5 Bd3 Nc6 O-O Be7 c4 Nb4", {4: "La contre-attaque.", 6: "On chasse d'abord le cavalier.", 10: "Le cavalier e4 est soutenu.", 16: "Les Noirs questionnent le fou d3."}),
    L("Piège : la copie trop fidèle", "e4 e5 Nf3 Nf6 Nxe5 Nxe4 Qe2 Nf6 Nc6+", {6: "L'erreur : il fallait jouer d6.", 7: "La dame attaque le cavalier.", 9: "Échec à la découverte : la dame noire est perdue."}, "blancs")]),
 O("sicilienne", "Défense sicilienne", SO, "noir", "B20-B99", "Les Noirs échangent un pion d'aile contre un pion central et jouent pour gagner.",
   ["Développer vite et attaquer le roi.", "Selon la variante : grand roque, puis g4 et h4.", "Occuper la case d5."],
   ["Exploiter la colonne c semi-ouverte.", "Attaquer à l'aile dame avec b5.", "Préparer la rupture d5."],
   [L("Variante Najdorf", "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be3 e5 Nb3 Be6 f3 Be7 Qd2", {2: "Le combat commence.", 6: "Un pion c contre un pion d : la colonne c s'ouvre.", 10: "a6 prend b5 et prépare b5.", 12: "Les Noirs chassent le cavalier, au prix de la case d5."}),
    L("Variante du Dragon", "e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 g6 Be3 Bg7 f3 O-O Qd2 Nc6 O-O-O", {10: "Le fou ira sur la grande diagonale.", 13: "f3 soutient e4 et prépare l'attaque.", 17: "Roques opposés : la course est lancée."}),
    L("Variante Taïmanov", "e4 c5 Nf3 e6 d4 cxd4 Nxd4 Nc6 Nc3 Qc7 Be3 a6 Qd2 Nf6 O-O-O Bb4", {4: "Souple : le fou f8 garde toutes ses options.", 10: "La dame contrôle e5.", 16: "Pression sur e4."}),
    L("Variante Alapine", "e4 c5 c3 Nf6 e5 Nd5 d4 cxd4 Nf3 Nc6 cxd4 d6 Bc4", {3: "Les Blancs préparent d4.", 4: "La meilleure réponse : attaquer e4.", 12: "On conteste e5 aussitôt."}),
    L("Piège : le fou enfermé", "e4 c5 Nf3 Nc6 Bc4 e6 O-O a6 a3 b5 Ba2 c4", {5: "Le fou regarde un mur : e6 arrive.", 10: "Il est chassé.", 12: "Le fou a2 est enterré pour longtemps."})]),
 O("francaise", "Défense française", SO, "noir", "C00-C19", "Une chaîne solide, un contre-jeu à l'aile dame, et un fou c8 à libérer.",
   ["Garder l'espace gagné par e5.", "Attaquer à l'aile roi.", "Soutenir d4 avec c3."],
   ["Attaquer la chaîne par c5, puis f6.", "Résoudre le problème du fou c8.", "Pression sur d4 avec Cc6 et Db6."],
   [L("Variante d'avance", "e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 a3 Nh6 b4 cxd4 cxd4 Nf5", {5: "Les Blancs ferment le centre.", 6: "On attaque la base de la chaîne.", 10: "Encore un attaquant sur d4.", 16: "Le cavalier arrive sur sa meilleure case."}),
    L("Variante Winawer", "e4 e6 d4 d5 Nc3 Bb4 e5 c5 a3 Bxc3+ bxc3 Ne7 Qg4 Qc7", {6: "Le clouage attaque e4.", 10: "Les Noirs abîment la structure.", 13: "La dame vise g7.", 14: "Les Noirs offrent des pions pour l'initiative."}),
    L("Variante Tarrasch", "e4 e6 d4 d5 Nd2 Nf6 e5 Nfd7 Bd3 c5 c3 Nc6 Ne2 cxd4 cxd4 f6", {5: "Le cavalier évite le clouage.", 16: "La seconde rupture, contre la tête de la chaîne."}),
    L("Piège : le pion d4 empoisonné", "e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 Bd3 cxd4 cxd4 Nxd4 Nxd4 Qxd4 Bb5+", {12: "On échange d'abord.", 14: "Un cavalier trop gourmand : il manquait Fd7.", 17: "Échec à la découverte : la dame est perdue."}, "blancs")]),
 O("caro-kann", "Défense Caro-Kann", SO, "noir", "B10-B19", "La solidité de la Française, avec un fou c8 libre.",
   ["Gagner de l'espace avec e5.", "Chasser le fou f5 avec h4 et Cg3.", "Jouer c4 dans l'attaque Panov."],
   ["Sortir le fou avant e6.", "Préparer c5.", "Viser une finale saine."],
   [L("Variante classique", "e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 h4 h6 Nf3 Nd7 h5 Bh7 Bd3 Bxd3 Qxd3", {2: "c6 prépare d5.", 8: "Le fou sort : tout l'intérêt de l'ouverture.", 12: "h6 évite h5 et l'enfermement du fou."}),
    L("Variante d'avance", "e4 c6 d4 d5 e5 Bf5 Nf3 e6 Be2 c5 Be3 Qb6 Nc3 Nc6", {6: "Dehors avant e6.", 10: "La rupture, même au prix d'un temps."}),
    L("Attaque Panov", "e4 c6 d4 d5 exd5 cxd5 c4 Nf6 Nc3 e6 Nf3 Be7 cxd5 Nxd5 Bd3", {7: "Les Blancs veulent des pièces actives.", 14: "Il en sortira un pion isolé en d4."}),
    L("Piège : le mat en d6", "e4 c6 d4 d5 Nc3 dxe4 Nxe4 Nd7 Qe2 Ngf6 Nd6#", {8: "Solide, mais attention à la suite.", 9: "La dame regarde e7 à travers l'échiquier.", 10: "Naturel, et perdant.", 11: "Le pion e7 est cloué : mat."}, "blancs")]),
 O("scandinave", "Défense scandinave", SO, "noir", "B01", "Attaquer e4 dès le premier coup. Peu de théorie, des schémas clairs.",
   ["Gagner des temps sur la dame noire.", "Prendre le centre avec d4."],
   ["Placer la dame en a5 ou d6.", "Structure solide avec c6 et e6, fou en f5 ou g4."],
   [L("Dame en a5", "e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6 Nf3 c6 Bc4 Bf5 Bd2 e6", {5: "Un temps gagné.", 6: "La case la plus solide.", 10: "La dame aura une retraite.", 12: "Le fou sort avant e6."}),
    L("Variante moderne", "e4 d5 exd5 Nf6 d4 Nxd5 Nf3 g6 c4 Nb6 Nc3 Bg7", {4: "On reprendra avec le cavalier.", 10: "Il reste actif et surveille c4."})]),
 O("gambit-dame", "Gambit dame", FE, "blanc", "D06-D69", "Le pion c attaque d5. Un combat stratégique pour le centre.",
   ["Pression sur la colonne c.", "Attaque de minorité dans la variante d'échange.", "Rupture e4."],
   ["Tenir d5, puis jouer c5.", "Activer le fou c8.", "Échanger des pièces pour respirer."],
   [L("Refusé, ligne orthodoxe", "d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 h6 Bh4 b6", {3: "L'offre n'en est pas une : le pion se récupère.", 7: "Le clouage augmente la pression.", 14: "Le fou ira en b7."}),
    L("Variante d'échange", "d4 d5 c4 e6 Nc3 Nf6 cxd5 exd5 Bg5 Be7 e3 c6 Bd3 O-O Qc2 Nbd7", {7: "La structure est fixée.", 15: "Prépare le plan b4-b5 : l'attaque de minorité."}),
    L("Gambit accepté", "d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5 O-O a6", {4: "Les Noirs prennent, mais ne garderont pas le pion.", 10: "Aussitôt, on attaque d4."}),
    L("Piège : l'éléphant", "d4 d5 c4 e6 Nc3 Nf6 Bg5 Nbd7 cxd5 exd5 Nxd5 Nxd5 Bxd8 Bb4+ Qd2 Bxd2+ Kxd2 Kxd8", {11: "Les Blancs croient le cavalier cloué.", 12: "Il ne l'était qu'en apparence.", 14: "Un échec, et la dame revient avec une pièce de plus."}, "noirs")]),
 O("slave", "Défense slave", FE, "noir", "D10-D19", "Défendre d5 avec c6 pour garder libre le fou c8.",
   ["Récupérer c4 avec a4.", "Prendre le centre avec e4."],
   ["Sortir le fou en f5 ou g4.", "Prendre c4 au bon moment.", "Rompre par c5 ou e5."],
   [L("Ligne principale", "d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6 Bxc4 Bb4 O-O O-O", {4: "Solide, et le fou c8 reste libre.", 8: "Menace b5.", 9: "a4 l'empêche, mais affaiblit b4.", 14: "Justement."}),
    L("Semi-slave", "d4 d5 c4 c6 Nf3 Nf6 Nc3 e6 e3 Nbd7 Bd3 dxc4 Bxc4 b5 Bd3 Bb7", {8: "Une forteresse souple.", 12: "Au bon moment, on prend et on gagne de l'espace."})]),
 O("londres", "Système de Londres", FE, "blanc", "D02", "Le même schéma contre presque tout : d4, Ff4, e3, c3.",
   ["Installer un cavalier en e5.", "Attaquer à l'aile roi avec Fd3 et Df3.", "Ou jouer e4."],
   ["Attaquer d4 et b2 par c5 et Db6.", "Échanger le fou f4."],
   [L("Schéma de base", "d4 d5 Bf4 Nf6 e3 c5 c3 Nc6 Nd2 e6 Ngf3 Bd6 Bg3 O-O Bd3", {3: "Le fou sort avant e3.", 7: "Le triangle c3-d4-e3.", 13: "Le fou se replie : l'échanger en g3 ouvrirait la colonne h."}),
    L("Contre l'indienne", "d4 Nf6 Bf4 g6 e3 Bg7 Nf3 O-O Be2 d6 h3", {11: "h3 garde une retraite au fou en h2."})]),
 O("est-indienne", "Défense est-indienne", SF, "noir", "E60-E99", "Laisser le centre aux Blancs, puis le frapper avec e5 ou c5. Pour les attaquants.",
   ["Avancer à l'aile dame avec c5.", "Ouvrir la colonne c."],
   ["Fermer le centre, puis lancer f5, g5 et g4.", "Attaquer le roi blanc."],
   [L("Variante classique", "d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5 O-O Nc6 d5 Ne7", {7: "Les Blancs prennent tout le centre.", 12: "Le coup thématique.", 15: "Centre fermé : chacun attaque sur son aile.", 16: "Le cavalier va vers g6 et f4."}),
    L("Variante Sämisch", "d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 f3 O-O Be3 e5 d5 Nh5 Qd2 f5", {9: "f3 consolide e4.", 16: "La rupture arrive aussitôt."})]),
 O("nimzo", "Défense nimzo-indienne", SF, "noir", "E20-E59", "Clouer le cavalier c3 pour contrôler e4. Souple et profonde.",
   ["Obtenir la paire de fous avec a3.", "Construire un centre avec e4."],
   ["Doubler les pions c et les attaquer.", "Contrôler les cases claires avec b6 et Fb7."],
   [L("Variante Rubinstein", "d4 Nf6 c4 e6 Nc3 Bb4 e3 O-O Bd3 d5 Nf3 c5 O-O Nc6 a3 Bxc3 bxc3", {6: "Le clouage empêche e4.", 16: "Le fou contre la structure.", 17: "Pions doublés, mais centre mobile."}),
    L("Variante classique", "d4 Nf6 c4 e6 Nc3 Bb4 Qc2 O-O a3 Bxc3+ Qxc3 b6 Bg5 Bb7", {7: "Aucun pion doublé.", 14: "Les Noirs visent e4 et g2."})]),
 O("grunfeld", "Défense Grünfeld", SF, "noir", "D70-D99", "Offrir un grand centre aux Blancs pour mieux l'attaquer.",
   ["Avancer le centre par d5.", "Soutenir d4 avec toutes les pièces."],
   ["Attaquer d4 avec c5, Fg7 et Cc6.", "Jouer la majorité de l'aile dame en finale."],
   [L("Variante d'échange", "d4 Nf6 c4 g6 Nc3 d5 cxd5 Nxd5 e4 Nxc3 bxc3 Bg7 Nf3 c5 Rb1 O-O", {6: "La signature de l'ouverture.", 11: "Un centre imposant… et une cible.", 14: "L'attaque commence."})]),
 O("anglaise", "Ouverture anglaise", FL, "blanc", "A10-A39", "Contrôler d5 depuis l'aile. Souple, elle rejoint souvent d'autres ouvertures.",
   ["Fianchetto en g2 et pression sur la grande diagonale.", "Expansion par b4."],
   ["Prendre le centre avec e5 et d5.", "Ou jouer symétrique avec c5."],
   [L("Sicilienne inversée", "c4 e5 Nc3 Nf6 Nf3 Nc6 g3 d5 cxd5 Nxd5 Bg2 Nb6 O-O Be7", {8: "Les Noirs jouent une Sicilienne avec un temps de moins.", 12: "Le cavalier évite les échanges qui aident les Blancs."}),
    L("Symétrique", "c4 c5 Nf3 Nf6 Nc3 Nc6 g3 g6 Bg2 Bg7 O-O O-O d4", {13: "Le premier qui ouvre prend l'initiative."})]),
]
