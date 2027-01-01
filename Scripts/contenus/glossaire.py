"""Glossaire français. Chaque ligne : terme | définition. Les leçons liées sont déduites de leur liste `termes`."""
import importlib

TEXTE = """
Abandon | Reconnaître sa défaite avant le mat. Au début, joue jusqu'au bout : l'adversaire peut encore se tromper.
Accumulation de petits avantages | Méthode de Steinitz : réunir de légers avantages durables avant d'attaquer.
Ailes | Les deux moitiés de l'échiquier : aile dame, colonnes a à d ; aile roi, colonnes e à h.
Analyse | Étude d'une position ou d'une partie pour comprendre les bons coups et les erreurs.
Analyse rétrograde | Méthode qui part des mats et remonte les coups pour calculer toutes les positions d'une finale.
Arbitre | Personne qui veille au respect des règles pendant un tournoi.
Attaque | Suite de menaces dirigée contre une cible, le plus souvent le roi.
Attaque de minorité | Avancer moins de pions que l'adversaire sur une aile, pour lui créer un pion faible.
Attaque double | Un coup qui crée deux menaces à la fois. La fourchette en est la forme la plus connue.
Attraction | Forcer une pièce adverse à venir sur une case où elle sera vulnérable.
Avant-poste | Case avancée, soutenue par un pion, d'où aucun pion adverse ne peut chasser ta pièce.
Avantage | Supériorité matérielle ou positionnelle d'un camp.
Aveugle (partie à l') | Partie jouée sans voir l'échiquier, en annonçant les coups.
Barrage | Placer une tour ou une dame pour interdire au roi adverse de traverser une ligne.
Batterie | Deux pièces alignées sur la même ligne et visant la même cible, comme une dame devant un fou.
Blitz | Partie rapide, de 3 à 10 minutes par joueur environ.
Blocage | Placer une pièce devant un pion pour l'empêcher d'avancer.
Boîte | Zone dans laquelle on enferme le roi adverse avant de le mater.
Bon fou | Fou dont les propres pions occupent les cases de l'autre couleur : il circule librement.
Bullet | Partie très rapide, de moins de 3 minutes par joueur.
Cadeau grec | Sacrifice du fou en h7 ou h2, suivi de Cg5 ou Cg4 et de l'arrivée de la dame.
Cadence | Temps de réflexion accordé à chaque joueur, avec ou sans incrément.
Calcul | Imaginer une suite de coups et ses réponses sans toucher aux pièces.
Camp | L'un des deux joueurs, ou sa moitié d'échiquier.
Case de blocage | Case située juste devant un pion passé. Un cavalier y est très efficace.
Case de promotion | Dernière case de la colonne d'un pion, où il se transforme.
Case faible | Case qu'aucun pion de son camp ne peut plus contrôler.
Cases clés | Cases dont l'occupation par le roi garantit le gain ou la nulle, surtout en finale de pions.
Cavalier | Pièce qui se déplace en L et saute par-dessus les autres. Il vaut environ 3 points.
Centre | Les cases d4, e4, d5 et e5. Le contrôler donne de l'espace et de l'activité.
Centre fermé | Centre bloqué par des pions qui se font face. Le jeu passe alors sur les ailes.
Centre mobile | Pions centraux qui peuvent avancer. Leur force dépend du moment choisi.
Chaîne de pions | Pions qui se protègent l'un l'autre en diagonale. On l'attaque à sa base.
Classement Elo | Nombre qui estime la force d'un joueur d'après ses résultats.
Clouage | Une pièce ne peut bouger sans découvrir une pièce plus précieuse placée derrière elle.
Clouage absolu | Clouage sur le roi : la pièce n'a pas le droit de quitter la ligne.
Clouage relatif | Clouage sur une autre pièce que le roi : partir est permis, mais coûteux.
Colonne | Ligne verticale de huit cases, désignée par une lettre de a à h.
Colonne ouverte | Colonne sans aucun pion, idéale pour les tours.
Colonne semi-ouverte | Colonne où il ne reste que des pions adverses.
Combinaison | Suite forcée, souvent avec sacrifice, qui mène à un gain précis.
Compensation | Avantage reçu en échange de matériel : initiative, espace, attaque.
Complexe de cases | Ensemble de cases d'une même couleur affaiblies en même temps, souvent après la perte d'un fou.
Consolidation | Mettre ses pièces en sécurité après un gain de matériel, avant de chercher plus.
Contre-attaque | Répondre à une menace par une menace au moins aussi forte.
Contre-gambit | Répondre à un gambit en offrant à son tour un pion.
Contre-jeu | Menaces créées par le défenseur pour détourner l'attaquant.
Contrôle | Une pièce contrôle une case quand elle pourrait y capturer.
Conversion | Transformer un avantage en victoire.
Coordination | Coopération des pièces vers un même but.
Coup calme | Coup sans échec ni prise, dont la force apparaît plus tard.
Coup candidat | Coup jugé digne d'être calculé avant de choisir.
Coup d'attente | Coup qui ne change rien à la position, mais oblige l'adversaire à jouer.
Coup de repos | Autre nom du coup d'attente, fréquent en finale.
Coup forcé | Coup qui est le seul possible, ou le seul qui ne perd pas tout de suite.
Coup intermédiaire | Coup inséré au milieu d'une suite attendue, comme un échec avant de reprendre.
Coup légal | Coup autorisé par les règles : il ne laisse pas son propre roi en échec.
Coup scellé | Ancien usage : à l'ajournement, le dernier coup était écrit et placé sous enveloppe.
Dame | La pièce la plus puissante : elle se déplace comme la tour et le fou. Elle vaut environ 9 points.
Damer | Transformer un pion en dame.
Découverte | Attaque libérée par le départ d'une pièce placée devant.
Défense | Ouverture choisie par les Noirs, ou action de parer une menace.
Défense de Philidor | Méthode de nulle en finale de tours : barrière sur la sixième rangée, puis échecs par derrière.
Défense de Vancura | Méthode de nulle contre un pion a ou h : la tour attaque le pion par le côté.
Défenseur | Pièce qui protège une case ou une autre pièce.
Demi-coup | Coup d'un seul camp. Un coup complet en compte deux.
Demi-point | Score d'une partie nulle pour chaque joueur.
Départage | Règle qui classe les joueurs arrivés avec le même nombre de points.
Dernière rangée | Rangée du roque. Un roi sans case de fuite y craint le mat du couloir.
Déséquilibre | Différence entre les deux camps qui oriente le plan : structure, pièces, espace.
Développement | Sortir ses pièces de leur case de départ vers des cases actives.
Déviation | Forcer un défenseur à quitter son poste.
Diagonale | Ligne oblique de cases de même couleur, domaine du fou et de la dame.
Diagramme | Dessin d'une position à un moment de la partie.
Domination | Contrôler toutes les cases de fuite d'une pièce adverse.
Donner de l'air | Avancer un pion du roque pour offrir une case de fuite au roi.
Doubler les tours | Placer deux tours sur la même colonne ou la même rangée.
Drapeau | Fin du temps d'un joueur. « Tomber » signifie perdre au temps.
Échange | Prise suivie d'une reprise de valeur comparable.
Échec | Attaque directe du roi. Il faut y répondre immédiatement.
Échec à la découverte | Échec donné par une pièce quand celle qui la masquait s'écarte.
Échec double | Échec donné par deux pièces en même temps : le roi doit bouger.
Échec perpétuel | Série d'échecs sans fin qui mène à la nulle par répétition.
Échiquier | Plateau de 64 cases. La case h1, à droite du joueur blanc, est claire.
En prise | Se dit d'une pièce que l'adversaire peut capturer avec profit.
Enfilade | Attaque de deux pièces alignées, la plus précieuse devant.
Équilibre dynamique | Position égale où chaque camp a des atouts différents.
Espace | Nombre de cases contrôlées dans le camp adverse. Il facilite les manœuvres.
Étude | Position composée où il faut trouver un gain ou une nulle remarquable.
Évaluation | Jugement sur une position, exprimé en mots ou en points.
FEN | Code d'une ligne qui décrit entièrement une position.
Fianchetto | Développement d'un fou en g2, b2, g7 ou b7, sur une grande diagonale.
FIDE | Fédération internationale des échecs, fondée à Paris en 1924. Elle fixe les règles et les titres.
Finale | Dernière phase de la partie, quand il reste peu de pièces et que le roi devient actif.
Finale de cavaliers | Finale où un pion passé éloigné vaut cher : le cavalier se déplace lentement.
Finale de dames | Finale où chaque camp a encore sa dame. Les échecs perpétuels y sont fréquents.
Finale de fous | Finale qui dépend beaucoup de la couleur des cases où sont les pions.
Finale de pions | Finale où il ne reste que les rois et les pions. Le calcul y est exact.
Finale de tours | La finale la plus fréquente. L'activité de la tour y prime sur un pion.
Finale théorique | Finale dont le résultat est connu avec un jeu parfait.
Flanc | Synonyme d'aile.
Forteresse | Position défensive que l'adversaire ne peut pas percer malgré son avantage.
Fou | Pièce qui se déplace en diagonale. Il vaut environ 3 points et garde toujours sa couleur de cases.
Fou dame | Fou placé au départ à côté de la dame.
Fou roi | Fou placé au départ à côté du roi.
Fourchette | Attaque de deux cibles ou plus par une seule pièce.
Fous de couleurs opposées | Chaque camp a un fou, l'un sur cases claires, l'autre sur cases foncées.
Gaffe | Erreur grave qui perd du matériel ou la partie.
Gambit | Offre d'un pion dans l'ouverture pour gagner du temps ou de l'espace.
Glicko-2 | Système de classement qui mesure aussi l'incertitude. L'app l'utilise pour tes puzzles.
Grand maître | Titre le plus élevé accordé par la Fédération internationale, hors champion du monde.
Grand roque | Roque côté dame : le roi va en c1 ou c8.
Hypermoderne | École qui contrôle le centre à distance, avec les pièces plutôt qu'avec les pions.
Imprécision | Petite erreur qui réduit un peu les chances de gain.
Incrément | Temps ajouté à la pendule après chaque coup.
Initiative | Avantage du joueur qui crée les menaces et oblige l'autre à répondre.
Interférence | Placer une pièce entre deux pièces adverses pour couper leur liaison.
Interposition | Placer une pièce entre l'attaquant et la cible. L'une des trois parades à un échec.
J'adoube | Formule dite avant de recentrer une pièce sans intention de la jouer.
Jeu positionnel | Recherche d'améliorations durables plutôt que de menaces immédiates.
Leela Chess Zero | Moteur libre fondé sur un réseau de neurones, au style très positionnel.
Ligne principale | Suite jugée la meilleure pour les deux camps dans une analyse.
Liquidation | Série d'échanges qui conduit à une position plus simple.
Maia | Réseau de neurones entraîné à prédire les coups des joueurs humains, niveau par niveau.
Majorité | Avoir plus de pions que l'adversaire sur une aile. Elle peut créer un pion passé.
Manœuvre | Déplacement d'une pièce en plusieurs coups vers une meilleure case.
Marche du roi | Déplacement du roi au milieu de l'échiquier, normal en finale, risqué avant.
Mat | Le roi est en échec et ne peut y échapper. La partie est terminée.
Mat à l'étouffée | Mat d'un cavalier contre un roi bloqué par ses propres pièces.
Mat arabe | Mat donné dans un coin par une tour protégée par un cavalier.
Mat d'Anastasie | Mat d'une tour sur la colonne h, un cavalier en e7 fermant les cases de fuite.
Mat d'épaulette | Mat où le roi est coincé entre deux de ses propres pièces, souvent ses tours.
Mat de Boden | Mat donné par deux fous croisés contre un roi ayant fait le grand roque.
Mat de l'escalier | Mat donné par deux pièces lourdes, qui repoussent le roi rangée après rangée.
Mat de Légal | Mat donné par trois pièces mineures après un sacrifice de dame.
Mat de Morphy | Mat d'un fou et d'une tour contre un roi au coin.
Mat des deux fous | Mat donné par deux fous qui contrôlent des diagonales voisines.
Mat du berger | Mat en quatre coups sur f7, avec la dame et le fou.
Mat du couloir | Mat sur la dernière rangée, le roi étant enfermé derrière ses pions.
Mat du sot | Le mat le plus rapide : 1. f3 e5 2. g4 Dh4 mat.
Mat en deux | Position où un camp peut forcer le mat au deuxième coup.
Matériel | Ensemble des pièces et pions d'un camp, compté en points.
Mauvais fou | Fou gêné par ses propres pions, placés sur sa couleur de cases.
Menace | Ce que l'adversaire jouerait si tu passais ton tour.
Milieu de jeu | Phase centrale de la partie, après le développement.
Miniature | Partie courte, gagnée en moins de vingt-cinq coups environ.
Moteur | Programme qui joue et analyse les positions, comme Stockfish.
Moulin | Suite d'échecs à la découverte qui ramasse du matériel à chaque tour.
MultiPV | Affichage de plusieurs variantes principales par un moteur.
NNUE | Petit réseau de neurones qui évalue les positions dans Stockfish.
Notation algébrique | Écriture des coups : initiale de la pièce, puis case d'arrivée.
Nulle | Partie sans vainqueur : chaque joueur marque un demi-point.
Occupation | Présence d'une pièce sur une case ou une ligne. À distinguer du contrôle.
Opposition | Les deux rois se font face, une case entre eux. Celui qui n'est pas au trait en profite.
Opposition distante | Opposition avec trois ou cinq cases entre les deux rois.
Ouverture | Les premiers coups de la partie, consacrés au centre, au développement et au roque.
Paire de fous | Posséder ses deux fous quand l'adversaire n'a plus les siens.
Parade | Réponse à un échec ou à une menace.
Partie à la pendule | Partie où chaque joueur dispose d'un temps limité.
Partie simultanée | Un joueur affronte plusieurs adversaires en même temps.
Pat | Aucun coup légal sans être en échec : la partie est nulle.
Pendule | Double horloge qui mesure le temps de chaque joueur.
Percée | Poussée ou sacrifice de pions pour créer un pion passé.
Perte de temps | Coup qui n'améliore rien, ou pièce rejouée sans raison.
Petit roque | Roque côté roi : le roi va en g1 ou g8.
PGN | Format de fichier pour enregistrer une partie, ses variantes et ses commentaires.
Pièce active | Pièce qui contrôle beaucoup de cases utiles.
Pièce en prise | Pièce que l'adversaire peut capturer gratuitement ou à bon compte.
Pièce lourde | La dame ou la tour.
Pièce mineure | Le cavalier ou le fou.
Pièce touchée | En tournoi, une pièce touchée volontairement doit être jouée si un coup légal existe.
Pion | L'unité de base. Il avance tout droit, prend en diagonale et peut se promouvoir.
Pion arriéré | Pion resté derrière ses voisins, sur une case qu'il ne peut quitter sans perte.
Pion candidat | Dans une majorité, le pion sans adversaire en face : il avance le premier.
Pion empoisonné | Pion que l'on peut prendre, mais à un prix trop élevé.
Pion isolé | Pion sans pion ami sur les colonnes voisines.
Pion passé | Pion qu'aucun pion adverse ne peut plus arrêter.
Pion passé éloigné | Pion passé loin des autres pions. Il attire le roi adverse.
Pion passé protégé | Pion passé défendu par un autre pion. C'est un atout durable.
Pion tour | Pion des colonnes a ou h. En finale, il est plus souvent nul.
Pions doublés | Deux pions du même camp sur une même colonne.
Pions liés | Pions situés sur des colonnes voisines, capables de se soutenir.
Pions pendants | Deux pions liés, sans voisins, souvent en c4 et d4 : dynamiques mais exposés.
Plan | But à moyen terme qui donne un sens à plusieurs coups.
Pont | Interposition de la tour sur la quatrième rangée, dans la position de Lucena.
Position critique | Moment où le choix du coup change le résultat attendu.
Position de Lucena | Finale gagnante de tour et pion contre tour, grâce à la technique du pont.
Position de Philidor | Défense nulle en finale de tours : la tour garde la sixième rangée, puis donne des échecs de loin.
Position fermée | Position aux pions bloqués, favorable aux cavaliers et aux manœuvres.
Position ouverte | Position aux lignes libres, favorable aux fous et aux tours.
Précision | Pourcentage qui résume la qualité de tes coups dans une partie.
Précoup | Coup préparé pendant le tour adverse et joué aussitôt après.
Prise | Capture d'une pièce adverse en occupant sa case.
Prise en passant | Capture d'un pion qui vient d'avancer de deux cases, comme s'il n'avait avancé que d'une.
Promotion | Transformation d'un pion arrivé sur la dernière rangée.
Prophylaxie | Empêcher le plan adverse avant qu'il ne se réalise.
Qualité | Différence entre une tour et une pièce mineure, environ deux points.
Quintuple répétition | La même position pour la cinquième fois : la partie est nulle d'office.
Rangée | Ligne horizontale de huit cases, numérotée de 1 à 8.
Rapide | Partie de 10 à 60 minutes par joueur environ.
Rayon X | Action d'une pièce à longue portée à travers une autre pièce.
Règle des 50 coups | Nulle réclamable après cinquante coups sans prise ni poussée de pion.
Règle des 75 coups | Nulle automatique après soixante-quinze coups sans prise ni poussée de pion.
Règle des deux faiblesses | Créer une seconde cible pour déborder une défense qui tient sur la première.
Règle du carré | Moyen de savoir si un roi peut rattraper un pion passé.
Répertoire | Ensemble des ouvertures qu'un joueur a choisi de jouer.
Répétition | Nulle réclamable quand la même position apparaît trois fois.
Répétition espacée | Méthode de révision qui revoit chaque élément juste avant de l'oublier.
Roi | La pièce à protéger. Il se déplace d'une case dans toutes les directions.
Ronde | Étape d'un tournoi où chacun joue une partie.
Roque | Coup double du roi et d'une tour, qui met le roi à l'abri.
Roques opposés | Les rois sont sur des ailes différentes : chacun attaque avec ses pions.
Rupture | Poussée de pion qui ouvre une ligne ou attaque une chaîne.
Sacrifice | Don volontaire de matériel pour obtenir autre chose.
Sacrifice de qualité | Donner une tour contre un fou ou un cavalier pour un avantage durable.
Sacrifice positionnel | Sacrifice sans gain immédiat, pour un avantage durable.
Schéma de mat | Disposition typique de pièces qui donne mat.
Septième rangée | Rangée où sont les pions adverses au départ. Une tour y est très forte.
Simplification | Échanges qui rendent la position plus claire.
Sous-promotion | Promotion en tour, fou ou cavalier plutôt qu'en dame.
Stockfish | Moteur libre parmi les plus forts du monde. Il sert de référence dans l'app.
Stratégie | Ensemble des plans à long terme.
Structure de pions | Disposition des pions, qui dicte souvent les plans.
Surcharge | Une pièce a plus de tâches défensives qu'elle ne peut en remplir.
Système suisse | Tournoi où l'on rencontre des joueurs ayant un score proche du sien.
Table de finales | Base qui donne le résultat exact de toutes les positions avec peu de pièces. KazÉchecs n'en contient pas.
Tactique | Suites courtes et concrètes : fourchettes, clouages, mats.
Temps | Unité de développement : un coup. Gagner un temps, c'est développer en menaçant.
Temps de réserve | Coup de pion gardé pour la fin, afin de laisser l'adversaire en zugzwang.
Tension | Situation où des pions peuvent se prendre, sans que personne ne le fasse encore.
Théorie | Coups connus et étudiés, surtout dans l'ouverture et les finales.
Tour | Pièce qui se déplace en ligne droite. Elle vaut environ 5 points.
Tour active | Tour placée sur une ligne ouverte ou derrière un pion passé.
Tournoi toutes rondes | Tournoi où chaque joueur affronte tous les autres.
Trait | Droit et obligation de jouer. « Trait aux Blancs » : c'est à eux.
Transposition | Arriver à une position connue par un autre ordre de coups.
Triangulation | Manœuvre du roi qui parcourt un triangle pour perdre un temps.
Trou | Autre nom d'une case faible dans une structure de pions.
Variante | Suite de coups possible à partir d'une position.
Visualisation | Capacité à voir la position future sans déplacer les pièces.
Zeitnot | Manque de temps à la pendule.
Zugzwang | Obligation de jouer alors que tout coup détériore la position.
Zwischenzug | Mot allemand pour le coup intermédiaire.
"""

_liens = {}
for n in range(1, 7):
    for l in importlib.import_module(f"niveau{n}").LECONS:
        for t in l["termes"]:
            _liens.setdefault(t, []).append(l["id"])

TERMES = []
for l in TEXTE.strip().split("\n"):
    t, d = l.split(" | ")
    TERMES.append(dict(terme=t, definition=d, lecons=_liens.pop(t, [])))
assert not _liens, f"termes sans définition : {sorted(_liens)}"
assert len({t["terme"] for t in TERMES}) == len(TERMES) >= 150
