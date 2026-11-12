# Fidelity Review Guide

This guide is the detailed procedure for checking that a Typst episode preserves
its raw transcript. The short rules live in `AGENTS.md`; this file explains how
to apply them and how to recover when they were not applied.

## 1. Source of truth

The hierarchy is strict:

```text
RAWs/surahs/<surah>/<episode>.txt   ← canonical verbatim transcript
surahs/<surah>/<episode>.typ        ← formatting-only conversion
```

- The `.typ` file must contain **exactly the same words, in the same order**, as
  the matching `.txt` file.
- Formatting may change: Typst markup, paragraph breaks, lists, punctuation,
  Quran/hadith wrappers, and `*` → `۝` verse separators.
- Words may not change. This includes fillers, repetitions, false starts, asides,
  dialect forms, honorifics, and Quran/hadith wording.
- Never edit a raw file to match a typeset file. If the raw is wrong, fix the raw
  first, commit it, then regenerate the Typst file.

## 2. Before formatting

1. Confirm the raw transcript was produced with `prompts/01_transcribe.md`.
2. Check the raw for audiovisual noise, speaker labels, and headings. These
   should not be present in the raw at all.
3. Commit the raw file **before** generating or regenerating the `.typ` file:

   ```bash
   git add RAWs/surahs/<surah>/<episode>.txt
   git commit -m "feat(<surah>): add episode <n> raw transcript"
   ```

   A raw file that is not committed is not a stable source of truth.

## 3. Formatting pass

Use `prompts/02_typst_format.md`. The only allowed transformations are:

| Allowed | Examples |
|---|---|
| Typst markup | `#import`, headings, `#v`, `#line`, `#align` |
| Verse markup | `﴿...﴾` → `#quran[...]` |
| Hadith markup | `«...»` → `#hadith[...]` |
| Layout | Paragraph breaks, lists, numbering |
| Punctuation | Adding or normalizing punctuation |
| Verse separators | `*` → `۝` inside long verses |
| Bold | `*text*` around existing words |

Anything that changes the word sequence is forbidden. The most common mistakes
are listed in §7.

### Quran and hadith

Copy the quotation exactly as it appears in the raw. Strip only the surrounding
`﴿...﴾` or `«...»` delimiters. Do **not** complete a quotation from memory, add a
missing phrase, or correct a narration. If the raw omits a word, the Typst file
must omit it too. If you believe the raw is wrong, stop and report it; do not
silently fix it.

## 4. Automated check

Run the checker from the repository root:

```bash
python3 scripts/verify_fidelity.py
```

It compares every `RAWs/surahs/*/*.txt` file with the matching
`surahs/*/*.typ` file. To check one episode:

```bash
python3 scripts/verify_fidelity.py --episode 57-alhadid/01
```

Useful options:

```bash
# Show surrounding words for each difference
python3 scripts/verify_fidelity.py --episode 57-alhadid/01 --context 8

# Limit output while reviewing a large drift
python3 scripts/verify_fidelity.py --episode 57-alhadid/01 --max-blocks 20

# Print only the summary lines
python3 scripts/verify_fidelity.py --max-blocks 1
```

Exit codes:

- `0` — every episode has zero content-level differences.
- `1` — at least one episode has differences, or no episode pairs were found.

### What the checker ignores

The checker removes Typst markup and normalizes:

- Arabic diacritics and Quranic annotation marks;
- punctuation, quotation marks, brackets, and verse separators (`*`, `۝`);
- tatweel;
- alef/hamza variants (`أ إ آ ٱ` → `ا`), `ى` → `ي`, `ئ` → `ي`, `ؤ` → `و`,
  `ة` → `ه`, and Persian `ک`/`ی`;
- list markers at the start of a line.

### What the checker does not ignore

It still reports:

- different words or word order;
- dropped or added fillers, repetitions, asides, and honorifics;
- dialect normalization (`أنتو` → `أنتم`, `ما فيش` → `مفيش`);
- definite-article changes (`الرأفة والرحمة` → `رأفة ورحمة`);
- different Quran/hadith wording, even if the replacement is a valid narration;
- duplicated or truncated verses.

If the checker flags a spelling variant that is genuinely only orthographic,
prefer fixing the text to match the raw. Do not add case-specific exceptions to
the checker unless the variant is a general rule that should apply everywhere.

## 5. Manual review

For each flagged block:

1. Open the raw line shown in `RAW` and the Typst line shown in `TYP`.
2. Decide whether the difference is:
   - an allowed formatting change (then improve the checker’s normalization);
   - a Typst error (fix the Typst file);
   - a raw error (fix the raw first, commit, regenerate).
3. Re-run the checker after each batch of fixes.

Do not rely only on the summary count. A single `REPLACE` block can hide a
dropped Quranic phrase or a meaning reversal.

## 6. Remediation

### Small drift (a handful of blocks)

Patch the `.typ` file directly, copying the raw wording. Keep the existing
markup, paragraph layout, bold, and verse blocks. Re-run the checker until it
passes.

### Large drift (dozens of blocks)

Do not patch word by word. Regenerate the `.typ` file from the raw:

1. Keep the mandatory heading and the existing document structure.
2. Convert `﴿...﴾` → `#quran[...]` and `«...»` → `#hadith[...]`.
3. Replace `*` inside verses with `۝`.
4. Preserve the current bold spans, `#align(center)` verse blocks, and closing
   rule where they still match the raw.
5. Re-run the checker. Expect zero content blocks.

The 01 episode is the reference case for a large drift: its Typst file was
produced from an earlier, differently transcribed raw, so it reads like an
edited version rather than a formatting conversion.

## 7. Failure catalog

These are the failures found in practice. Check for them explicitly.

### Quran and hadith

- A phrase is dropped from a verse (`أَضَلَّ أَعْمَالَهُمْ`,
  `وَإِيَّاكَ نَسْتَعِينُ`, `النِّسَاءَ`, `عَلَىٰ إِبْرَاهِيمَ`).
- A verse is “completed” from memory with words the raw does not contain.
- A hadith is replaced by a different narration (`الصُّبْح` → `الفجر في جماعة`).
- A hadith loses part of its wording (`مِنْ قَوْمِكَ`).
- An honorific is added (`صلى الله عليه وسلم`, `رضي الله عنه`, `اللهم`).
- A verse is split into fragments and one fragment is duplicated.

### Language and dialect

- Egyptian forms are formalized (`أنتو` → `أنتم`, `انتوا` → `أنتم`,
  `ما جاهدتوش` → `مجاهدتوش`).
- Colloquial spellings are changed (`ما فيش` → `مفيش`, `برضو` → `برضه`).
- Grammar or word choice is “corrected” (`ما تعرفش` → `تعرف`,
  `وبيقبيض` → `وبيقيد`).
- A preposition is changed (`على الأجر` → `عن الأجر`).

### Structure

- An authorial aside is removed because it looks like a digression.
- A repeated phrase is removed because it looks redundant.
- Sentences are reordered to improve flow.
- A partial verse is added as a heading or an example, then quoted again in full.
- A quotation is truncated to one word (`#quran[هُوَ]`) before being repeated.

## 8. Sign-off checklist

Before committing an episode:

- [ ] The raw `.txt` is committed and matches the current transcript.
- [ ] `python3 scripts/verify_fidelity.py` reports `PASS` for the episode.
- [ ] No content-level differences remain, including dialect, honorifics, and
      Quran/hadith wording.
- [ ] `bash build.sh` succeeds.
- [ ] The generated PDF has been spot-checked for the episode’s first page, last
      page, and any long verse block.
