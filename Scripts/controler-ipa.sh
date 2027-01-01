#!/bin/bash
# Contrôle l'IPA produite : structure, architecture, identité, réseaux, absence de profil et d'iPad.
# Usage : controler-ipa.sh <ipa> [version attendue]
set -euo pipefail
ipa="${1:?ipa manquante}"; version="${2:-}"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
unzip -q "$ipa" -d "$t"
app="$t/Payload/KazEchecs.app"
echec() { echo "✗ $1" >&2; exit 1; }
ok() { echo "✓ $1"; }
[ "$(ls "$t")" = Payload ] || echec "contenu inattendu hors de Payload"
[ "$(ls "$t/Payload")" = KazEchecs.app ] || echec "Payload doit contenir seulement KazEchecs.app"
ok "structure Payload/KazEchecs.app"
lire() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
[ "$(lipo -archs "$app/KazEchecs")" = arm64 ] || echec "binaire non arm64"; ok "binaire arm64"
vtool -show-build "$app/KazEchecs" | grep -q 'platform IOS$' || echec "binaire non destiné à iOS"; ok "plateforme iOS"
[ "$(lire CFBundleIdentifier)" = fr.jeho974.kazechecs ] || echec "identifiant de bundle"; ok "bundle $(lire CFBundleIdentifier)"
v=$(lire CFBundleShortVersionString)
if [ -n "$version" ] && [ "$v" != "$version" ]; then echec "version $v au lieu de $version"; fi
ok "version $v ($(lire CFBundleVersion))"
famille=$(plutil -extract UIDeviceFamily json -o - "$app/Info.plist")
[ "$famille" = "[1,2]" ] || echec "UIDeviceFamily vaut $famille au lieu de [1,2]"; ok "iPhone et iPad"
lire MinimumOSVersion | grep -q '^26' || echec "version minimale d'iOS"; ok "iOS $(lire MinimumOSVersion) minimum"
[ ! -e "$app/embedded.mobileprovision" ] || echec "profil de provisionnement présent"; ok "aucun profil"
[ ! -d "$app/PlugIns" ] || echec "extension présente"; ok "aucune extension"
if codesign -d --entitlements - "$app" 2>/dev/null | grep -q '<key>'; then echec "droits présents"; fi; ok "aucun droit déclaré"
s=$(shasum -a 256 "$app/Reseaux/nn-1a298aa575a0.nnue" | cut -d' ' -f1)
[ "$s" = 1a298aa575a085434d29027978dc36867fe9c5bcea9376654b7a8eba1e52dfc2 ] || echec "réseau Stockfish"; ok "réseau Stockfish"
for m in Maia3-5M Maia3-23M; do [ -s "$app/Reseaux/$m.mlmodelc/weights/weight.bin" ] || echec "réseau $m"; done; ok "réseaux Maia-3"
[ -z "$(find "$app" -name '*.mlpackage')" ] || echec "modèles Maia sources embarqués en double"; ok "aucun modèle en double"
n=$(sqlite3 "$app/Puzzles.sqlite" 'SELECT count(*) FROM puzzles')
[ "$n" -ge 100000 ] || echec "$n puzzles"; ok "$n puzzles"
n=$(sqlite3 "$app/Ouvertures.sqlite" 'SELECT count(*) FROM ouvertures'); [ "$n" -ge 3500 ] || echec "$n ouvertures"; ok "$n positions d'ouverture"
