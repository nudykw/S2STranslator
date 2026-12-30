#!/usr/bin/env bash
# Build TinyASR (P03_08) and install the static library + headers into
# Vendor/tinyasr/, then download the model packs for the app's languages.
#
# TinyASR is GPL-3.0-or-later (code and models) — see
# THIRD_PARTY_LICENSES.md. Requires: git, cargo (Rust 2024 edition),
# curl, gzip. Set SKIP_MODELS=1 (CI builds) to install only the library
# and headers, without downloading the model packs into Application Support.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${ROOT}/Vendor/tinyasr"
MODELS_DEST="${HOME}/Library/Application Support/S2STranslator/Models/TinyASR"
REPO="https://github.com/dkaraush/tinyasr.git"
HF="https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models"

SKIP_MODELS="${SKIP_MODELS:-0}"

if [ -f "${DEST}/lib/libtinyasr.a" ] && [ -f "${DEST}/include/tinyasr.h" ] \
    && { [ "${SKIP_MODELS}" = "1" ] \
         || { [ -f "${MODELS_DEST}/en-ru-uk.tzf" ] && [ -f "${MODELS_DEST}/tinylid.bin" ] \
              && [ -f "${MODELS_DEST}/silero_vad.onnx" ]; }; }; then
    echo "TinyASR already present in ${DEST}"
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

echo "Cloning ${REPO} (sparse: src, include, Cargo.toml) …"
git clone --depth 1 --filter=blob:none --sparse "${REPO}" "${TMP}/src" >/dev/null
git -C "${TMP}/src" sparse-checkout set --no-cone '/src/' '/include/' '/Cargo.toml' >/dev/null

echo "Building libtinyasr.a (cargo build --release --features c-api) …"
(cd "${TMP}/src" && cargo build --release --features c-api >/dev/null 2>&1)

mkdir -p "${DEST}/lib" "${DEST}/include"
cp "${TMP}/src/target/release/libtinyasr.a" "${DEST}/lib/"
cp "${TMP}/src/include/tinyasr.h" "${TMP}/src/include/tinylid.h" "${DEST}/include/"

if [ "${SKIP_MODELS}" = "1" ]; then
    echo "Installed TinyASR library to ${DEST} (models skipped: SKIP_MODELS=1)"
    exit 0
fi

mkdir -p "${MODELS_DEST}"
for name in en-ru-uk.tzf tinylid.bin silero_vad.onnx; do
    if [ ! -f "${MODELS_DEST}/${name}" ]; then
        echo "Downloading ${name} …"
        curl -fL --retry 3 -o "${MODELS_DEST}/${name}.gz" "${HF}/${name}.gz"
        gunzip -f "${MODELS_DEST}/${name}.gz"
    fi
done

echo "Installed TinyASR to ${DEST}; models in ${MODELS_DEST}"
