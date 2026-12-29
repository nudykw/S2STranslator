#!/bin/bash
# Sign the SwiftPM-built `s2st` CLI with the same identity as the app
# ("S2ST Self-Signed", identifier local.s2st.translator) so its
# designated requirement matches the app's. Without this the CLI is
# ad-hoc signed, gets a fresh cdhash on every `swift build`, and the
# Keychain prompts for the Gemini key on every run — "Always Allow"
# never sticks because the identity changes.
#
# Usage: ./scripts/sign_cli.sh [debug|release]   (default: debug)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEYCHAIN="$HOME/Library/Keychains/s2st-signing.keychain-db"
IDENTITY="S2ST Self-Signed"
CONFIG="${1:-debug}"
BIN="$ROOT/.build/${CONFIG}/s2st"

if [ ! -f "$BIN" ]; then
    echo "binary not found: $BIN (run 'swift build -c $CONFIG' first)" >&2
    exit 1
fi
if [ ! -f "$KEYCHAIN" ]; then
    echo "warning: keychain $KEYCHAIN not found, leaving CLI ad-hoc signed" >&2
    exit 0
fi
security unlock-keychain -p s2st "$KEYCHAIN"
codesign --force --sign "$IDENTITY" --identifier local.s2st.translator \
    --keychain "$KEYCHAIN" "$BIN"
codesign --verify --strict "$BIN"
codesign -d -r- "$BIN" 2>&1 | grep designated
echo "signed $BIN with $IDENTITY"