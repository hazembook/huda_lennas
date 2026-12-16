#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

bash scripts/build_apk.sh

VERSION_LINE="$(sed -n 's/^version:[[:space:]]*//p' app/pubspec.yaml | head -n1)"
VERSION_NAME="${VERSION_LINE%%+*}"
TAG="v$VERSION_NAME"

if [[ -z "${RELEASE_NOTES:-}" ]]; then
  if [[ -f "$ROOT/dist/release_notes.md" ]]; then
    RELEASE_NOTES="$(cat "$ROOT/dist/release_notes.md")"
  else
    RELEASE_NOTES="إصدار جديد من تطبيق هُدًى لِّلنَّاسِ."
  fi
fi

shopt -s nullglob
assets=(dist/huda-reader-*.apk dist/latest.json)

if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" "${assets[@]}" --clobber
  gh release edit "$TAG" \
    --title "هُدًى لِّلنَّاسِ $VERSION_NAME" \
    --notes "$RELEASE_NOTES" \
    --latest
else
  gh release create "$TAG" "${assets[@]}" \
    --title "هُدًى لِّلنَّاسِ $VERSION_NAME" \
    --notes "$RELEASE_NOTES" \
    --latest
fi

echo
echo "Published $TAG"
echo "Manifest: https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/latest/download/latest.json"
