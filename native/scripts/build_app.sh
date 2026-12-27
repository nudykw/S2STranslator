#!/bin/bash
# Build, sign and install S2STranslator.app.
#
# Signing uses the self-signed identity "S2ST Self-Signed" (keychain
# ~/Library/Keychains/s2st-signing.keychain-db). Why: TCC (Screen & System
# Audio Recording) keys ad-hoc signed apps by cdhash, so every rebuild
# forced the user to re-grant the permission. A certificate identity makes
# the designated requirement stable across rebuilds.
#
# One-time setup of the identity (already done on this Mac):
#   openssl req -x509 -newkey rsa:2048 -keyout key.pem -out cert.pem -days 3650 -nodes \
#     -subj "/CN=S2ST Self-Signed" \
#     -addext "keyUsage=critical,digitalSignature" \
#     -addext "extendedKeyUsage=critical,codeSigning" \
#     -addext "basicConstraints=critical,CA:FALSE"
#   openssl pkcs12 -export -legacy -out s2st.p12 -inkey key.pem -in cert.pem -passout pass:s2st
#   security create-keychain -p s2st ~/Library/Keychains/s2st-signing.keychain-db
#   security unlock-keychain -p s2st ~/Library/Keychains/s2st-signing.keychain-db
#   security import s2st.p12 -k ~/Library/Keychains/s2st-signing.keychain-db -P s2st -T /usr/bin/codesign -A
#   security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k s2st ~/Library/Keychains/s2st-signing.keychain-db
#   security list-keychains -d user -s <existing...> ~/Library/Keychains/s2st-signing.keychain-db
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEYCHAIN="$HOME/Library/Keychains/s2st-signing.keychain-db"
IDENTITY="S2ST Self-Signed"
DERIVED="${DERIVED:-/tmp/s2st-dd}"
DEST="/Applications/S2STranslator.app"

cd "$ROOT/App"
xcodegen generate >/dev/null
xcodebuild -project S2STranslator.xcodeproj -scheme S2STranslator \
  -configuration "${CONFIG:-Debug}" -derivedDataPath "$DERIVED" build 2>&1 \
  | grep -E "error:|BUILD" || true

APP="$DERIVED/Build/Products/${CONFIG:-Debug}/S2STranslator.app"
pkill -f "S2STranslator.app/Contents/MacOS" 2>/dev/null || true
sleep 1
rm -rf "$DEST"
cp -R "$APP" "$DEST"

if [ -f "$KEYCHAIN" ]; then
  security unlock-keychain -p s2st "$KEYCHAIN"
  codesign --force --deep --sign "$IDENTITY" --keychain "$KEYCHAIN" "$DEST"
  codesign --verify --deep --strict "$DEST"
  echo "signed with $IDENTITY (TCC permission persists across rebuilds)"
else
  echo "warning: keychain $KEYCHAIN not found, app stays ad-hoc signed"
fi

open "$DEST"
