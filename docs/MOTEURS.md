# Moteurs

| | Stockfish 19 | Maia-3 5M et 23M |
|---|---|---|
| Rôle | analyse, bilans, adversaire « Stockfish » (10 niveaux) | adversaires humains, probabilité des coups à un niveau donné |
| Forme | sources C++ compilées dans l'app, réseau `nn-1a298aa575a0` | Core ML 16 bits, converti depuis PyTorch |
| Chargement | à la première recherche | au premier coup |
| Contrôle | mats, MultiPV, annulation, redémarrage, 100 parties | probabilités comparées à PyTorch : écart maximal de 1,01 point |

- Une recherche à la fois ; un bilan de fond s'interrompt pour l'écran affiché, puis reprend la position.
- Threads et mémoire réduits si l'iPhone chauffe ou économise sa batterie. Réseaux libérés sur alerte mémoire.
- Aucun moteur n'est chargé au lancement de l'app.
- Les niveaux affichés sont internes : ce ne sont pas des Elo officiels.
- Lc0 a été mesuré puis écarté : [ESSAI_LC0.md](ESSAI_LC0.md).
