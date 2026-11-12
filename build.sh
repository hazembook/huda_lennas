#!/usr/bin/env bash
mkdir -p dist

echo "==> 1. جاري بناء الكتاب الكامل..."
typst compile --font-path ~/.local/share/fonts --root . --font-path ~/.local/share/fonts main.typ dist/كتاب_هدى_للناس_ألوان.pdf
typst compile --font-path ~/.local/share/fonts --root . --input bw=true main.typ dist/كتاب_هدى_للناس_طباعة_BW.pdf

echo "==> 2. جاري بناء كتيب سورة الحديد..."
typst compile --font-path ~/.local/share/fonts --root . surahs/57-alhadid/index.typ dist/سورة_الحديد_ألوان.pdf
typst compile --font-path ~/.local/share/fonts --root . --input bw=true surahs/57-alhadid/index.typ dist/سورة_الحديد_طباعة_BW.pdf

echo "✓ تم استخراج جميع ملفات الـ PDF بنجاح داخل مجلد dist/"
