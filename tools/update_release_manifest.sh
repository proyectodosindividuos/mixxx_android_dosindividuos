#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST_XML="$ROOT_DIR/packaging/android/AndroidManifest.xml"
OUT_JSON="$ROOT_DIR/update_manifest.json"
REPO_SLUG="proyectodosindividuos/mixxx-android-bridge"

VERSION_CODE="$(grep -oP 'android:versionCode="\K[^"]+' "$MANIFEST_XML" | head -n 1)"
VERSION_NAME="$(grep -oP 'android:versionName="\K[^"]+' "$MANIFEST_XML" | head -n 1)"
APK_NAME="mixxx-android-v${VERSION_NAME}-signed.apk"
APK_PATH="$ROOT_DIR/$APK_NAME"

if [[ ! -f "$APK_PATH" ]]; then
  echo "ERROR: No se encontró el APK firmado: $APK_PATH" >&2
  exit 1
fi

SIZE_BYTES="$(stat -c%s "$APK_PATH")"
SHA256_HEX="$(sha256sum "$APK_PATH" | awk '{print $1}')"
NOTES="${1:-"- Actualización v${VERSION_NAME} (versionCode ${VERSION_CODE})"}"

jq -n \
  --argjson version_code "$VERSION_CODE" \
  --arg version_name "$VERSION_NAME" \
  --arg apk_name "$APK_NAME" \
  --arg apk_url "https://github.com/${REPO_SLUG}/releases/download/v${VERSION_NAME}/${APK_NAME}" \
  --arg release_url "https://github.com/${REPO_SLUG}/releases" \
  --argjson size "$SIZE_BYTES" \
  --arg sha256 "$SHA256_HEX" \
  --arg notes "$NOTES" \
  '{
    version_code: $version_code,
    version_name: $version_name,
    apk_name: $apk_name,
    apk_url: $apk_url,
    release_url: $release_url,
    size: $size,
    sha256: $sha256,
    notes: $notes
  }' > "$OUT_JSON"

echo "Actualizado $OUT_JSON -> v$VERSION_NAME (versionCode $VERSION_CODE, size $SIZE_BYTES, sha256 $SHA256_HEX)"
