#!/bin/bash
# Télécharge les réseaux neuronaux officiels et vérifie leur empreinte SHA-256.
# Usage : telecharger-reseaux.sh <dossier>
set -euo pipefail
dossier="${1:?dossier de destination manquant}"
mkdir -p "$dossier"

empreinte() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

obtenir() { # nom url sha256
  local f="$dossier/$1"
  if [ -f "$f" ] && [ "$(empreinte "$f")" = "$3" ]; then echo "✓ $1 déjà présent"; return; fi
  curl --proto '=https' --fail --location --retry 5 --retry-all-errors --silent --show-error -o "$f.partiel" "$2"
  local s; s=$(empreinte "$f.partiel")
  if [ "$s" != "$3" ]; then echo "✗ $1 : empreinte $s inattendue" >&2; rm -f "$f.partiel"; exit 1; fi
  mv "$f.partiel" "$f"; echo "✓ $1 vérifié"
}

obtenir nn-1a298aa575a0.nnue https://tests.stockfishchess.org/api/nn/nn-1a298aa575a0.nnue \
  1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2
