# KazÉchecs

App iPhone et iPad native, en français, pour apprendre et jouer aux échecs hors ligne, sans compte, sans publicité, sans traceur.

- **Jouer** : adversaires humains (Maia-3) ou Stockfish 19, partie à deux, coach, toutes les cadences.
- **Apprendre** : 97 leçons, finales jouées contre le moteur, ouvertures et répertoire, parties célèbres, vision de l'échiquier, glossaire.
- **Puzzles** : 100 000 puzzles Lichess, niveau adaptatif, thèmes, course, survie, révision des erreurs.
- **Analyse** : bilan de partie expliqué, analyse libre, bibliothèque, import PGN et FEN.

Fiche technique :

- iOS 26 minimum, iPhone et iPad, arm64.
- Livrée sous forme d'IPA **non signée** (Releases), à signer soi-même.
- Licence : **AGPL-3.0** ([LICENSE](LICENSE)). Éléments tiers : [THIRD_PARTY.md](THIRD_PARTY.md).

## Construire

```bash
Scripts/telecharger-reseaux.sh Reseaux   # réseaux officiels, vérifiés par SHA-256
brew install xcodegen && xcodegen generate
Scripts/construire-ipa.sh                # build/KazEchecs-unsigned.ipa
```

Tests du cœur (macOS, ou Linux avec Swift 6.2+) :

```bash
KAZECHECS_RESEAUX="$PWD/Reseaux" swift test -c release --package-path Paquets/KazCoeur -Xswiftc -enable-testing
```

## Documentation

- Suivi : [feuille de route](docs/ROADMAP.md), [journal](docs/JOURNAL.md), [changements](CHANGELOG.md), [audit](docs/AUDIT.md)
- Technique : [architecture](docs/ARCHITECTURE.md), [moteurs](docs/MOTEURS.md), [performances](docs/PERFORMANCES.md), [plan d'origine](docs/PLAN.md)
- Contenus et droits : [contenus](docs/CONTENUS.md), [licences](docs/LICENCES.md), [confidentialité](docs/CONFIDENTIALITE.md)
- Essais : [à vérifier sur l'iPhone](docs/TEST_IPHONE.md)
