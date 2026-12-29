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

# Bundle runtime dependencies so the .app works without Homebrew ONNX
# Runtime / espeak-ng on the target machine. The host binary already has
# @executable_path/../Frameworks in its rpath; only the absolute
# install names of espeak-ng / pcaudiolib need rewriting to @rpath.
# Debug builds carry the code in S2STranslator.debug.dylib; Release
# links it into the main executable (no .debug.dylib there).
bundle_dependencies() {
  local dest="$1"
  local frameworks="$dest/Contents/Frameworks"
  local host_bin="$dest/Contents/MacOS/S2STranslator"
  if [ -f "$dest/Contents/MacOS/S2STranslator.debug.dylib" ]; then
    host_bin="$dest/Contents/MacOS/S2STranslator.debug.dylib"
  fi
  local brew_prefix
  brew_prefix="$(brew --prefix espeak-ng)"
  mkdir -p "$frameworks" "$dest/Contents/Resources"

  # ONNX Runtime: install name is already @rpath/libonnxruntime.1.dylib.
  cp "$ROOT/Vendor/onnxruntime/lib/libonnxruntime.dylib" "$frameworks/libonnxruntime.1.dylib"

  # espeak-ng + its pcaudiolib dependency: absolute install names → @rpath.
  cp "$brew_prefix/lib/libespeak-ng.1.dylib" "$frameworks/libespeak-ng.1.dylib"
  install_name_tool -id @rpath/libespeak-ng.1.dylib "$frameworks/libespeak-ng.1.dylib"
  install_name_tool -change "$brew_prefix/lib/libespeak-ng.1.dylib" @rpath/libespeak-ng.1.dylib "$host_bin"

  local pcaudio_prefix
  pcaudio_prefix="$(brew --prefix pcaudiolib)"
  cp "$pcaudio_prefix/lib/libpcaudio.0.dylib" "$frameworks/libpcaudio.0.dylib"
  install_name_tool -id @rpath/libpcaudio.0.dylib "$frameworks/libpcaudio.0.dylib"
  install_name_tool -change "$pcaudio_prefix/lib/libpcaudio.0.dylib" @rpath/libpcaudio.0.dylib "$frameworks/libespeak-ng.1.dylib"

  # espeak-ng-data (dereference the Homebrew symlink).
  cp -RL "$brew_prefix/share/espeak-ng-data" "$dest/Contents/Resources/espeak-ng-data"
}
bundle_dependencies "$DEST"

if [ -f "$KEYCHAIN" ]; then
  security unlock-keychain -p s2st "$KEYCHAIN"
  codesign --force --deep --sign "$IDENTITY" --keychain "$KEYCHAIN" "$DEST"
  codesign --verify --deep --strict "$DEST"
  echo "signed with $IDENTITY (TCC permission persists across rebuilds)"
else
  echo "warning: keychain $KEYCHAIN not found, app stays ad-hoc signed"
fi

open "$DEST"
