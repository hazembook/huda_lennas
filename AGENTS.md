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
- `RAWs/surahs/<number>-<slug>/<ep>.txt`: Canonical verbatim transcript. This is the source of truth for the typeset episode.
- `surahs/<number>-<slug>/<ep>.typ`: Typeset episode. Must be a formatting-only conversion of the matching RAW file.
- `docs/REVIEW_GUIDE.md`: Detailed fidelity-review procedure and failure catalog.
- `scripts/verify_fidelity.py`: Automated word-level comparison between RAW and Typst files.
- `template.typ`: Core styles, dynamic headers, dual-mode palette (B&W/Color). Do NOT edit without explicit request.
- `main.typ`: Entry point for the full book (contains front matter, outline, chapter includes).
- `surahs/<number>-<slug>/index.typ`: Standalone booklet entry point for a single Surah.
- `prompts/`: Contains task-specific LLM instructions (`01_transcribe.md` and `02_typst_format.md`).

## 3. Typst Syntax Constraints for Episode Files
- **Header Import:** First line must be `#import "/template.typ": *`.
- **Title Syntax:** Line 3 must start with `== المجلس [رقم]: [عنوان] (الآيات X – Y)`. NEVER prefix with `سورة ...`.
- **Quranic Verses:** Wrapped with `#quran[text]` (brackets `﴿ ﴾` are added automatically by the template).
- **No Delimiters:** NEVER use bare `*` as verse separators (breaks Typst markup). Use `۝` or whitespace.
- **Hadith:** Wrapped with `#hadith[text]` (guillemets `« »` are added automatically).
- **Bold:** Use single asterisks `*text*` (never `**text**`).
- **Verbatim Text:** Strictly preserve the spoken Egyptian/scholarly lecture text. See section 4; never summarize or formalize into MSA.

## 4. Source of Truth & Fidelity
- The RAW transcript is canonical. The `.typ` file must contain exactly the same words in the same order.
- Allowed in `.typ`: Typst markup, paragraph/list layout, punctuation, and verse/hadith wrappers.
- Forbidden: summarizing, paraphrasing, formalizing Egyptian dialect, correcting grammar, adding/removing fillers or repetitions, completing Quran/hadith quotations, adding honorifics, or reordering text.
- Never edit a RAW file to match a `.typ` file. If the RAW is wrong, fix the RAW first, commit it, then regenerate the `.typ`.
- Commit `RAWs/` before generating or regenerating the corresponding `.typ` file. Do not leave new RAW files untracked.

## 5. Required Review Before Publishing
- Run `python3 scripts/verify_fidelity.py` before committing an episode.
- It must report zero content blocks for every episode. Any reported block is a real text difference unless it is a general orthographic variant missing from the checker's normalization.
- Fix the `.typ` file (or the RAW, if the RAW is wrong), then re-run the checker.
- For the manual checklist, failure catalog, and remediation workflow, follow `docs/REVIEW_GUIDE.md`.
