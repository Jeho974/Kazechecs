# KazÉchecs

App iPhone native, en français, pour apprendre et jouer aux échecs hors ligne : Stockfish 19 embarqué, sans compte, sans publicité, sans traceur.

- iOS 26 minimum, iPhone uniquement, arm64.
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

Plan : [docs/PLAN.md](docs/PLAN.md). Avancement : [docs/JOURNAL.md](docs/JOURNAL.md).
