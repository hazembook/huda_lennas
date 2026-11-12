#!/usr/bin/env bash
set -euo pipefail

FONT_DIR="$HOME/.local/share/fonts"
ROOT="--root ."
OUT_DIR="dist"

mkdir -p "$OUT_DIR"

echo "=========================================="
echo "==> 1. Building Full Book (Color)..."
echo "=========================================="
typst compile --font-path "$FONT_DIR" $ROOT main.typ "$OUT_DIR/huda-lin-nas_color.pdf"

echo "==> 1. Building Full Book (B&W Print)..."
typst compile --font-path "$FONT_DIR" $ROOT --input bw=true main.typ "$OUT_DIR/huda-lin-nas_bw.pdf"

echo ""
echo "=========================================="
echo "==> 2. Discovering & Building Surahs..."
echo "=========================================="

for index_file in surahs/*/index.typ; do
    [ -f "$index_file" ] || continue
    surah_slug=$(basename "$(dirname "$index_file")")

    echo "  -> Compiling Color: ${surah_slug}"
    typst compile --font-path "$FONT_DIR" $ROOT "$index_file" "$OUT_DIR/${surah_slug}_color.pdf"

    echo "  -> Compiling B&W:   ${surah_slug}"
    typst compile --font-path "$FONT_DIR" $ROOT --input bw=true "$index_file" "$OUT_DIR/${surah_slug}_bw.pdf"
done

echo ""
echo "=========================================="
echo "✓ All PDFs generated successfully in ./${OUT_DIR}/"
echo "=========================================="
