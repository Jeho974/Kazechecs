# Stockfish 19 embarqué

- Source : https://github.com/official-stockfish/Stockfish, tag `sf_19` (`edb0d9db6731067ec50ce619ff372b463bc4dd5d`), dossier `src/`.
- Licence : GPLv3, voir `stockfish/Copying.txt`.
- Réseau : `nn-1a298aa575a0.nnue`, téléchargé en CI par `Scripts/telecharger-reseaux.sh`, jamais commité.

## Différences avec l'original

1. Fichiers retirés car inutiles dans une app : `main.cpp`, `Makefile`, `universal/`.
2. `shm.h` : le partage du réseau entre processus (mémoire partagée POSIX et socket Unix, inadaptés au bac à sable iOS)
   est désactivé quand `KAZECHECS_MEMOIRE_LOCALE` est défini. Stockfish utilise alors son allocation locale existante.

Le pont `PontStockfish.cpp` pilote directement la classe `Stockfish::Engine` : il n'y a ni sous-processus,
ni redirection de `cin`/`cout`, donc aucun conflit de flux avec un autre moteur. Tous les symboles de Stockfish
restent dans l'espace de noms `Stockfish`.
