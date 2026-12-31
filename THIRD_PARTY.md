# Éléments tiers

KazÉchecs est publié sous AGPL-3.0. Il contient ou utilise :

| Élément | Version | Usage | Licence | Source |
|---|---|---|---|---|
| Stockfish | 19 (`sf_19`) | moteur, sources dans `Paquets/KazCoeur/Sources/CStockfish/stockfish` | GPLv3 | https://github.com/official-stockfish/Stockfish |
| Réseau NNUE | `nn-1a298aa575a0` | évaluation de Stockfish, téléchargé en CI | CC0 1.0 (entraîné sur des données Leela sous ODbL) | https://github.com/official-stockfish/networks |
| Maia-3 5M | `b6559de` | adversaires humains, converti en Core ML 16 bits par `Scripts/convertir-maia.py` | AGPL-3.0 (licence du dépôt, à laquelle renvoie la fiche du modèle) | https://github.com/CSSLab/maia3, https://huggingface.co/UofTCSSLab/Maia3-5M |
| Maia-3 23M | `51a0145` | idem, modèle plus fidèle | AGPL-3.0 (idem) | https://huggingface.co/UofTCSSLab/Maia3-23M |
| Puzzles Lichess | base publique de décembre 2026, 100 000 retenus | `Puzzles.sqlite`, produit par `Scripts/preparer-puzzles.py` | CC0 1.0 | https://database.lichess.org/#puzzles |
| chess-openings | `468fab6` | noms d'ouvertures traduits, `Ouvertures.sqlite`, produit par `Scripts/preparer-ouvertures.py` | CC0 1.0 | https://github.com/lichess-org/chess-openings |
| Glicko-2 | article de Mark Glickman | méthode réécrite dans `Progression` | domaine public | http://www.glicko.net/glicko/glicko2.pdf |
| incbin | copie de Stockfish | en-tête non utilisé à l'exécution | Unlicense | https://github.com/graphitemaster/incbin |
| Pièces « Terre cuite » | RhosGFX | dessins | CC0 1.0 | https://rhosgfx.itch.io |
| Pièces « Épuré » | chessnut, Alexis Luengas | dessins | Apache 2.0 | https://github.com/LexLuengas/chessnut-pieces |
| Pièces « Classique » | merida, Armando Hernández Marroquín | dessins | GPLv2+ | https://github.com/lichess-org/lila |

L'icône et la frise de lambrequins sont des dessins originaux du projet.

Les sons sont synthétisés par `Scripts/generer-sons.py`. Leçons, finales, commentaires d'ouvertures et de parties célèbres, glossaire : textes originaux (`Scripts/contenus`). Les coups des parties célèbres sont des faits historiques, dans le domaine public.

Écarté faute de licence publiée : réseaux de Lc0 (voir `docs/ESSAI_LC0.md`).
