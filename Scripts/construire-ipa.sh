#!/bin/bash
# Archive l'app sans signature et produit build/KazEchecs-unsigned.ipa.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build/Payload build/KazEchecs.xcarchive build/*.ipa
mkdir -p build
xcodebuild archive -project KazEchecs.xcodeproj -scheme KazEchecs \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath build/KazEchecs.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  > build/archive.log 2>&1 || { grep -E '(error|warning): ' build/archive.log | sort -u | head -80; tail -30 build/archive.log; exit 1; }
grep -E 'warning: ' build/archive.log | grep -v 'CStockfish' | sort -u | head -40 || true
mkdir -p build/Payload
cp -R build/KazEchecs.xcarchive/Products/Applications/KazEchecs.app build/Payload/
(cd build && zip -qry KazEchecs-unsigned.ipa Payload)
