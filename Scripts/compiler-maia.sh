#!/bin/bash
# Compile les modèles Core ML de Maia-3 pour les embarquer dans l'app.
# Usage : compiler-maia.sh <dossier des .mlpackage> <dossier Reseaux>
set -euo pipefail
rm -rf "$2"/*.mlpackage  # les sources ne vont jamais dans l'app
for m in Maia3-5M Maia3-23M; do
  rm -rf "$2/$m.mlmodelc"
  xcrun coremlcompiler compile "$1/$m.mlpackage" "$2" >/dev/null
  [ -f "$2/$m.mlmodelc/weights/weight.bin" ] || { echo "✗ $m : compilation incomplète" >&2; exit 1; }
  echo "✓ $m compilé ($(du -sh "$2/$m.mlmodelc" | cut -f1))"
done
