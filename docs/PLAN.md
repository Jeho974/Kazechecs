# Plan de KazÉchecs

## Vérifications du 31 décembre 2026

| Élément | Constat | Source |
|---|---|---|
| Stockfish | 19 est la dernière version stable (tag `sf_19`). Réseau `nn-1a298aa575a0.nnue`, 98 511 183 octets | official-stockfish/Stockfish, tests.stockfishchess.org |
| Maia-3 | Code AGPL-3.0. Points de contrôle 5M (20,9 Mo) et 23M (91,8 Mo) sur Hugging Face | CSSLab/maia3, UofTCSSLab |
| Licence des poids Maia-3 | Aucune étiquette de licence sur Hugging Face ; la fiche du modèle renvoie au dépôt (« see repo for code/weights license »), dont la seule licence est l'AGPL-3.0. Poids traités comme AGPL-3.0 | fiche UofTCSSLab/Maia3-5M |
| Lc0 | 0.32.1 est la dernière version stable ; 0.33.0-rc0 est une préversion | LeelaChessZero/lc0 |
| Puzzles Lichess | 6 217 718 puzzles, CC0, champ `DailyDate` ajouté depuis | database.lichess.org |
| Ouvertures | CC0 | lichess-org/chess-openings |
| Xcode en CI | `macos-26`, Xcode 26.6, simulateurs iOS 26.5. Pas de simulateur iPhone 18 Pro Max : tests sur iPhone 17 Pro Max | actions/runner-images |

### Paquets évalués

- **StockfishEmbedded 1.18.0** (GPLv3, maintenu) : embarque un instantané de développement postérieur à Stockfish 19 et pilote le moteur en redirigeant `cin`/`cout`. Écarté : je veux la version 19 officielle et aucun flux global partagé. L'idée de l'allocation locale du réseau est reprise.
- **MaiaEmbedded 2.2.0** (AGPL-3.0, maintenu) : ne prend en charge que le modèle 79M (316 Mo, environ 755 Mio de mémoire). Écarté au profit d'une conversion Core ML du modèle 5M.
- **chesskit-engine 0.7.0** : Stockfish 17 et Lc0 0.31.1, en retard. Écarté.
- **dart-lc0** (GPLv3) : portage iOS de Lc0 sur processeur ; base de comparaison pour l'essai de Lc0.
- **chesskit-swift 0.9.0** (MIT) : non retenu ; règles écrites pour ce projet et validées par perft.

## Architecture

```
Paquets/KazCoeur        paquet Swift, testable sans simulateur
  ReglesEchecs          position 64 bits, coups légaux, SAN, FEN, PGN, fins de partie
  CStockfish            sources officielles sf_19 et pont C
  Moteurs               protocole MoteurEchecs, Stockfish, Maia, adversaires
  Coach                 classement des coups, précision, détecteurs de motifs
  Contenus              leçons, finales, ouvertures, parties, glossaire, puzzles (SQLite)
App                     module Interface : SwiftUI, SwiftData, cible iPhone
Scripts                 réseaux, IPA, préparation des données
```

- Les moteurs tournent dans le processus. Stockfish est appelé par sa classe C++ `Engine`, sans redirection de flux : ses symboles restent dans son espace de noms.
- `Regie` garantit une seule recherche à la fois. Les bilans de fond cèdent la place à l'écran affiché, puis refont la position interrompue. Les réseaux sont libérés sur alerte mémoire.
- Séance, répétition espacée et Glicko-2 dans le module `Progression`. Données du joueur dans SwiftData, puzzles et ouvertures dans SQLite en lecture seule.

## Risques

| Risque | Réponse |
|---|---|
| Fuite d'un arrêt de Stockfish (`exit`) si le réseau est invalide | taille du réseau contrôlée avant chargement, empreinte vérifiée en CI |
| Conversion Core ML de Maia-3 infidèle | comparaison des probabilités avec PyTorch en CI |
| Lc0 trop lent ou instable | essai mesuré, puis abandon documenté si besoin |
| Contenu pédagogique faux | chaque position et chaque solution contrôlées par Stockfish en CI |
| Signature FlareStore | IPA `v0.1.0` publiée dès la phase 0 |
