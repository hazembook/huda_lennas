#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

python3 scripts/build_app_assets.py

cd app
flutter pub get
flutter gen-l10n
flutter build apk --release --split-per-abi

mkdir -p "$ROOT/dist"
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
  "$ROOT/dist/huda-reader-arm64-v8a.apk"
cp build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk \
  "$ROOT/dist/huda-reader-armeabi-v7a.apk"

echo
echo "APKs:"
ls -lh "$ROOT"/dist/huda-reader-*.apk
sha256sum "$ROOT"/dist/huda-reader-*.apk
