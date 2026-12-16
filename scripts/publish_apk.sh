#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

bash scripts/build_apk.sh

VERSION_LINE="$(sed -n 's/^version:[[:space:]]*//p' app/pubspec.yaml | head -n1)"
VERSION_NAME="${VERSION_LINE%%+*}"
TAG="v$VERSION_NAME"

REPO="${GH_REPO:-$(git remote get-url origin 2>/dev/null | sed -E 's#.*github\.com[:/]##; s#\.git$##' || true)}"
REPO="${REPO:-hazembook/huda_lennas}"

if gh release view "$TAG" >/dev/null 2>&1; then
  echo "Release $TAG already exists. Bump versionName in app/pubspec.yaml (along with the versionCode) instead of reusing a published tag." >&2
  exit 1
fi

PREV_JSON="$(mktemp)"
trap 'rm -f "$PREV_JSON"' EXIT
if curl -fsSL -o "$PREV_JSON" \
  "https://github.com/$REPO/releases/latest/download/latest.json"; then
  python3 - "$PREV_JSON" dist/latest.json <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    previous = json.load(handle)
with open(sys.argv[2], encoding="utf-8") as handle:
    current = json.load(handle)

failures = []
for abi, apk in current.get("apks", {}).items():
    old = previous.get("apks", {}).get(abi)
    if old is not None and apk["versionCode"] <= old["versionCode"]:
        failures.append(
            f"{abi}: {apk['versionCode']} <= previously published {old['versionCode']}"
        )
if failures:
    print("New manifest must have a higher versionCode than the latest release:", file=sys.stderr)
    for failure in failures:
        print(f"  {failure}", file=sys.stderr)
    raise SystemExit(1)
PY
fi

shopt -s nullglob
assets=(dist/huda-reader-*.apk dist/latest.json)

if [[ -z "${RELEASE_NOTES:-}" ]]; then
  if [[ -f "$ROOT/dist/release_notes.md" ]]; then
    RELEASE_NOTES="$(cat "$ROOT/dist/release_notes.md")"
  else
    RELEASE_NOTES="إصدار جديد من تطبيق هُدًى لِّلنَّاسِ."
  fi
fi

gh release create "$TAG" "${assets[@]}" \
  --title "هُدًى لِّلنَّاسِ $VERSION_NAME" \
  --notes "$RELEASE_NOTES" \
  --latest

echo
echo "Published $TAG"
echo "Manifest: https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/latest/download/latest.json"
