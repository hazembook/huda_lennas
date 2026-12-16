#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION_LINE="$(sed -n 's/^version:[[:space:]]*//p' app/pubspec.yaml | head -n1)"
VERSION_NAME="${VERSION_LINE%%+*}"
VERSION_CODE="${VERSION_LINE##*+}"
if [[ -z "$VERSION_NAME" || "$VERSION_CODE" == "$VERSION_LINE" || ! "$VERSION_CODE" =~ ^[0-9]+$ ]]; then
  echo "app/pubspec.yaml must use 'version: X.Y.Z+N' (for example 1.0.1+2)" >&2
  exit 1
fi

python3 scripts/build_app_assets.py

cd app
flutter pub get
flutter gen-l10n
flutter build apk --release --split-per-abi
cd "$ROOT"

mkdir -p "$ROOT/dist"
cp app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
  "$ROOT/dist/huda-reader-arm64-v8a.apk"
cp app/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk \
  "$ROOT/dist/huda-reader-armeabi-v7a.apk"
cp app/build/app/outputs/flutter-apk/app-x86_64-release.apk \
  "$ROOT/dist/huda-reader-x86_64.apk"

REPO="${GH_REPO:-$(git remote get-url origin 2>/dev/null | sed -E 's#.*github\.com[:/]##; s#\.git$##' || true)}"
REPO="${REPO:-hazembook/huda-lil-nas}"
TAG="v$VERSION_NAME"
BASE_URL="https://github.com/$REPO/releases/download/$TAG"

if [[ -z "${RELEASE_NOTES:-}" && -f "$ROOT/dist/release_notes.md" ]]; then
  RELEASE_NOTES="$(cat "$ROOT/dist/release_notes.md")"
fi

python3 scripts/build_update_manifest.py \
  --dist "$ROOT/dist" \
  --version-name "$VERSION_NAME" \
  --version-code "$VERSION_CODE" \
  --base-url "$BASE_URL" \
  --metadata "$ROOT/app/build/app/outputs/apk/release/output-metadata.json" \
  --notes "${RELEASE_NOTES:-}"

echo
echo "APKs and update manifest:"
ls -lh "$ROOT"/dist/huda-reader-*.apk "$ROOT/dist/latest.json"
sha256sum "$ROOT"/dist/huda-reader-*.apk
