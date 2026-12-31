#!/bin/bash
# Télécharge les réseaux neuronaux officiels et vérifie leur empreinte SHA-256.
# Usage : telecharger-reseaux.sh <dossier> [stockfish|maia]   (« maia » : points de contrôle PyTorch à convertir)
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

case "${2:-stockfish}" in
  stockfish)
    obtenir nn-1a298aa575a0.nnue https://tests.stockfishchess.org/api/nn/nn-1a298aa575a0.nnue \
      1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2 ;;
  maia)
    hf=https://huggingface.co/UofTCSSLab
    obtenir maia3-5m.pt $hf/Maia3-5M/resolve/b6559de2398d7140b985f28fd2c19fb5e47ddabe/maia3-5m.pt \
      ba14208b2992d85502f5fb501934abf6aaaeb355e9f3fdf90e326911f562524f
    obtenir maia3-23m.pt $hf/Maia3-23M/resolve/51a0145a8178046f7de23119160b136672deeb2b/maia3-23m.pt \
      bce6cd1af5f0399ac7eed33fabb7a6a2ef6193662c2740f262bf93af7bfb3569 ;;
  *) echo "réseau inconnu : $2" >&2; exit 1 ;;
esac
