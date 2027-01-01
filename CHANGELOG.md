# Changements

## 2.0.0 (10) — 1er janvier 2027

### Ajouté
- « Mon Coach » : pose une question sur une position, un coup, une ouverture ou tes progrès. Chaque coup cité est légal, chaque variante se rejoue, et la source de la réponse est affichée.
- « Montre-moi », « Fais-moi pratiquer », « Ajouter à mes révisions » et « Revenir à la position ».
- Historique des questions, facultatif et gardé seulement sur l'iPhone.
- Reformulation facultative par le modèle d'Apple, sur l'iPhone, désactivée par défaut.

### Corrigé
- Analyse : un même coup n'apparaît plus deux fois parmi les lignes de Stockfish pendant le calcul.

### Reporté
- Services Lichess en ligne : ils demandent une connexion à un compte, impossible à tester ici.

## 1.4.0 (9) — 1er janvier 2027

### Ajouté
- Rappels par type (séance, objectif, révisions, puzzle du jour…), avec les jours, l'heure et la fréquence. Aucun sans ton accord, aucun si rien n'est dû.
- Raccourcis et Siri : puzzle du jour, séance, échiquier d'analyse.
- iPad : échiquier et panneau côte à côte en paysage, barre latérale, clavier.

### Corrigé
- VoiceOver : la barre de progression ne dépasse plus 100 % quand l'objectif du jour est dépassé.

### Reporté
- Widgets, activités en direct, iCloud et Apple Watch : ils demandent des droits de signature qui peuvent bloquer l'installation de l'IPA. Détails dans `docs/ECOSYSTEME.md`.

## 1.3.0 (8) — 1er janvier 2027

### Ajouté
- Trente leçons, quatorze ouvertures, quatorze finales, quatre parties célèbres et quarante-six termes, contrôlés par Stockfish pour toutes les positions.
- Test de validation des leçons, puis révision espacée.
- Ouvertures : fiche complète, arbre des variantes, répertoire en quatre groupes, réponses variées de l'adversaire.
- Finales : trois indices progressifs, positions voisines, changement de couleur, maîtrise après trois réussites sans aide.
- « Trouve le coup » dans les parties célèbres : 91 positions.
- Statistiques complètes, avec période au choix et taille des échantillons.
- Rapport de la semaine et export en PDF.

### Corrigé
- Gambit du roi : une variante présentée comme une erreur était jouable. Elle est remplacée par une vraie faute, confirmée par Stockfish.
- Test de placement entièrement raté ou réussi : l'app donne une limite, au lieu d'un chiffre faussement précis.

## 1.2.0 (7) — 1er janvier 2027

### Ajouté
- « Mon profil » : dix-sept compétences notées de 0 à 100 à partir de tes parties et de tes puzzles, avec fiabilité, évolution et priorité. Sans données suffisantes, aucun score n'est affiché.
- Erreurs récurrentes : seize types d'erreurs reconnus, avec une distinction entre habitude et accident.
- « Mes erreurs » : tes positions à rejouer selon six exercices (meilleur coup, menace, sauver, convertir, mater, défendre). Stockfish accepte tous les bons coups.
- Coach à trois niveaux : jusqu'à huit questions sur chaque faute, montrées sur l'échiquier, et comparaison de ton coup avec le meilleur.
- Test de placement adaptatif de 10 à 25 exercices, avec niveau de confiance et résultat par domaine.
- Séances de 5 à 60 minutes selon ton objectif et tes points faibles, qui se relaient d'un jour à l'autre.

### Amélioré
- La difficulté d'une série de puzzles suit tes réponses ; après un thème mal réussi, la séance ajoute la leçon correspondante.
- « Revoir mes erreurs » est séparé en « Mes erreurs » (tes parties) et « Revoir mes puzzles ».

## 1.1.0 (6) — 31 décembre 2026

### Ajouté
- Accueil adapté : premiers pas pour un débutant, outils directs pour un joueur confirmé, point faible et dernier bilan quand il y a des données.
- Menaces adverses à la demande et mode concentration pendant une partie.
- Profils de calcul Économique, Équilibré et Performance ; état réel des moteurs et de l'iPhone.
- Couleurs « Volcan » et « Mes couleurs », vitesse des déplacements, commandes pour gaucher.
- Page « Confidentialité ».

### Amélioré
- Ouverture d'un gros historique répartie sur tous les cœurs.
- Fin de partie : « Rejouer » et « Analyser la partie » restent visibles sans faire défiler.
- Petits iPhone : rangées resserrées, l'échiquier garde toute la largeur.
- Nouvelle partie : « Commencer » reste visible en bas de l'écran, sans faire défiler.
- Durée réelle du dernier lancement affichée dans Réglages › Moteurs.

### Corrigé
- Une gaffe portait « !! », le signe d'un coup brillant : elle porte « ?? ».
- L'erreur de lecture d'un PGN donne le numéro du coup.
- La barre d'évaluation paraissait vide quand les Blancs matent.
- « O-O » pouvait être coupé en fin de ligne, et les dates des graphiques tronquées.

## 1.0.1 (5)

### Corrigé
- Restaurer une sauvegarde ne peut plus faire perdre la progression : tout est contrôlé avant, puis remplacé en une seule fois.
- Un coup joué après la chute du drapeau est refusé, sans incrément. Même règle pour l'ordinateur et les coups préparés.
- Le temps de calcul du coach n'est plus décompté. Changer l'heure de l'iPhone n'a plus d'effet sur la pendule.
- Reprendre tous ses coups efface bien la partie en cours ; une réponse tardive du coach ne peut plus jouer un ancien coup.
- L'import ne crée plus de doublons et ne confond plus deux parties aux mêmes coups.
- L'annonce « la partie compte » suit exactement la règle du classement.

### Ajouté
- Copie automatique avant une restauration, et bouton pour revenir en arrière.
- Import en arrière-plan avec avancement, annulation et résumé ; fichiers PGN Windows et figurines acceptés.
- Nature de la partie affichée avant et après : classée, entraînement, libre, position choisie.
- Nulle automatique quand les pions sont tous bloqués et qu'aucun mat n'est possible.

## 1.0.0 (4)

Première version complète : voir [les notes](docs/versions/v1.0.0.md).
