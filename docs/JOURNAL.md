# Journal

Trois niveaux de vérification sont distingués : **CI** (macOS), **simulateur** et **iPhone** (à confirmer sur l’appareil).

## 31 décembre 2026 — Phase 0

- Sources officielles vérifiées (voir PLAN.md).
- `ReglesEchecs` écrit pour le projet : 14 séries perft exactes, dont la position initiale à la profondeur 5 et Kiwipete.
- Pont Stockfish 19 : mat, MultiPV, arrêts répétés, annulation, libération et redémarrage testés sous Linux.
- App minimale : échiquier complet et partie contre Stockfish.

## 31 décembre 2026 — Moteurs, contenus et interface (phases 1 à 6)

- Maia-3 5M et 23M convertis en Core ML 16 bits. Écart maximal avec PyTorch : 1,01 point de pourcentage (**CI**).
- Lc0 mesuré puis écarté, voir ESSAI_LC0.md.
- 67 leçons, 14 finales, 16 ouvertures, 21 parties célèbres, 197 termes. Chaque position et chaque solution contrôlées par Stockfish 19 (**CI**).
- 100 000 puzzles Lichess ; échantillon fixe de 1 200 puzzles rejoué par Stockfish, aucun désaccord (**CI**).
- 3 865 positions d'ouverture nommées en français.
- Interface : jouer, apprendre, puzzles, analyse, séance, progrès, réglages, sauvegarde, import.
- Parcours complets sur simulateur : partie contre Maia, bilan, leçon, puzzles, analyse, réglages, séance (**simulateur**). Ils ont révélé un plantage des couleurs dynamiques, corrigé et couvert par un test.
- Cent parties automatiques entre les adversaires, sans coup illégal ni blocage (**CI**).
- Écarts assumés : voir la section « Limites » de `docs/TEST_IPHONE.md`.
