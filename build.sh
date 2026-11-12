#!/usr/bin/env bash
set -euo pipefail

FONT_DIR="$HOME/.local/share/fonts"
ROOT="--root ."
OUT_DIR="dist"

mkdir -p "$OUT_DIR"

echo "=========================================="
echo "==> 1. Building Full Book (main.typ)..."
echo "=========================================="
typst compile --font-path "$FONT_DIR" $ROOT main.typ "$OUT_DIR/كتاب_هدى_للناس_ألوان.pdf"
typst compile --font-path "$FONT_DIR" $ROOT --input bw=true main.typ "$OUT_DIR/كتاب_هدى_للناس_طباعة_BW.pdf"

echo ""
echo "=========================================="
echo "==> 2. Discovering & Building Surah Booklets..."
echo "=========================================="

for index_file in surahs/*/index.typ; do
    [ -f "$index_file" ] || continue

    # Extract the Arabic title from index.typ (e.g., "سورة الحديد")
    raw_title=$(grep -m 1 'title:' "$index_file" | sed -E 's/.*title:[[:space:]]*"([^"]+)".*/\1/' | tr -d '\r')

    # Fallback to directory name if title extraction fails
    if [ -z "$raw_title" ]; then
        raw_title=$(basename "$(dirname "$index_file")")
    fi

    # Replace spaces with underscores for clean Linux filenames (e.g., "سورة_الحديد")
    surah_title="${raw_title// /_}"

    echo "  -> Compiling: ${surah_title} (${index_file})"
    typst compile --font-path "$FONT_DIR" $ROOT "$index_file" "$OUT_DIR/${surah_title}_ألوان.pdf"
    typst compile --font-path "$FONT_DIR" $ROOT --input bw=true "$index_file" "$OUT_DIR/${surah_title}_طباعة_BW.pdf"
done

echo ""
echo "=========================================="
echo "✓ All PDFs generated successfully in ./${OUT_DIR}/"
echo "=========================================="
