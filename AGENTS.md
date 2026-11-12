# AGENTS.md — Repository Guidelines for AI Agents

This repository maintains the book project **«هُدًى لِّلنَّاسِ»** (Tafsir of Al-Mufassal by Dr. Ahmed Abdel Moneim), typeset in **Typst**.

## 1. Build & Compilation
- Full build script: `bash build.sh`
- Compiles 4 outputs into `dist/`:
  - `dist/كتاب_هدى_للناس_ألوان.pdf` (Complete Book - Color)
  - `dist/كتاب_هدى_للناس_طباعة_BW.pdf` (Complete Book - B&W Print)
  - `dist/سورة_الحديد_ألوان.pdf` (Surah Booklet - Color)
  - `dist/سورة_الحديد_طباعة_BW.pdf` (Surah Booklet - B&W Print)
- Standard compilation command requires font path and root:
  `typst compile --font-path ~/.local/share/fonts --root . <input.typ> <output.pdf>`

## 2. Directory Architecture
- `template.typ`: Core styles, dynamic headers, dual-mode palette (B&W/Color). Do NOT edit without explicit request.
- `main.typ`: Entry point for the full book (contains front matter, outline, chapter includes).
- `surahs/<number>-<slug>/index.typ`: Standalone booklet entry point for a single Surah.
- `surahs/<number>-<slug>/<ep>.typ`: Individual lecture transcripts (e.g., `01.typ`, `02.typ`).
- `prompts/`: Contains task-specific LLM instructions (`01_transcribe.md` and `02_typst_format.md`).

## 3. Typst Syntax Constraints for Episode Files
- **Header Import:** First line must be `#import "/template.typ": *`.
- **Title Syntax:** Line 3 must start with `== المجلس [رقم]: [عنوان] (الآيات X – Y)`. NEVER prefix with `سورة ...`.
- **Quranic Verses:** Wrapped with `#quran[text]` (brackets `﴿ ﴾` are added automatically by the template).
- **No Delimiters:** NEVER use bare `*` as verse separators (breaks Typst markup). Use `۝` or whitespace.
- **Hadith:** Wrapped with `#hadith[text]` (guillemets `« »` are added automatically).
- **Bold:** Use single asterisks `*text*` (never `**text**`).
- **Verbatim Text:** Strictly preserve the spoken Egyptian/scholarly lecture text. Never summarize or formalize into MSA.
