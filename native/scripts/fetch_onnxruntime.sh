#!/usr/bin/env bash
# Fetch the ONNX Runtime 1.32.0 C API bundle (MIT) into Vendor/onnxruntime/.
# The bundle (~39 MB) is gitignored and must be fetched once before building
# the CPiper target. Requires: curl, tar, shasum.
set -euo pipefail

VERSION="1.32.0"
ASSET="onnxruntime-osx-arm64-${VERSION}.tgz"
URL="https://github.com/microsoft/onnxruntime/releases/download/v${VERSION}/${ASSET}"
EXPECTED_SHA256="8ddca23f532b9d4fbb279ba9b08dab6c0ac94fdc9aec2eb44a1db7049216c043"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${ROOT}/Vendor/onnxruntime"

if [ -f "${DEST}/lib/libonnxruntime.dylib" ] && [ -d "${DEST}/include" ]; then
    echo "ONNX Runtime ${VERSION} already present in ${DEST}"
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

echo "Downloading ${URL} …"
curl -fL --retry 3 -o "${TMP}/${ASSET}" "${URL}"

echo "Verifying SHA-256 …"
ACTUAL="$(shasum -a 256 "${TMP}/${ASSET}" | awk '{print $1}')"
if [ "${ACTUAL}" != "${EXPECTED_SHA256}" ]; then
    echo "SHA-256 mismatch: expected ${EXPECTED_SHA256}, got ${ACTUAL}" >&2
    exit 1
fi

echo "Extracting …"
tar -xzf "${TMP}/${ASSET}" -C "${TMP}"
# The archive contains onnxruntime-osx-arm64-<version>/ with include/ and lib/.
mkdir -p "${ROOT}/Vendor"
rm -rf "${DEST}"
mv "${TMP}"/onnxruntime-osx-arm64-*/ "${DEST}"

echo "Installed ONNX Runtime ${VERSION} to ${DEST}"
