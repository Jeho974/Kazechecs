# Essai de Lc0 (31 décembre 2026)

**Décision : Lc0 n'est pas dans la version 1.0.** Deux raisons, dont la première suffit.

1. **Licence des réseaux inconnue.** Le code de Lc0 est sous GPLv3 et les données d'entraînement sous ODbL, mais aucune licence n'est publiée pour les fichiers de réseaux (lczero.org, storage.lczero.org et dépôts LeelaChessZero consultés). Le §8 du cahier des charges impose alors de ne pas les inclure.
2. **Trop lent et trop lourd pour un second moteur d'analyse.**

## Mesure

Lc0 stable installé par Homebrew sur un exécuteur GitHub `macos-26` (Mac virtualisé, puce Apple), réseau `t1-256x10-distilled-swa-2432500` (37 Mo), 2 threads, 5 positions de 5 secondes. Rien n'a été distribué. Exécution : [journal de la mesure](https://github.com/Jeho974/Kazechecs/actions/runs/52956061856/job/163957225625).

| Calcul | Nœuds par seconde | Mémoire maximale |
|---|---|---|
| Processeur, BLAS (Accelerate) | 190 | 479 Mo |
| Processeur, Eigen | 29 | 425 Mo |
| Metal (GPU virtualisé) | 210 | 670 Mo |

**Limite de la mesure :** ce n'est pas un iPhone. Le GPU d'un Mac virtualisé est bridé et un iPhone 18 Pro Max ferait sans doute mieux avec Metal. La mémoire, elle, resterait du même ordre. L'essai n'a pas été poussé sur l'appareil, la question de la licence étant bloquante.

Pour rouvrir le sujet : obtenir une licence explicite pour un petit réseau, puis reprendre l'approche de `lichess-org/dart-lc0` (GPLv3).
