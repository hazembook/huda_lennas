You are an expert Typst typesetter. Format the provided raw Arabic lecture transcript into a clean, standalone Typst episode file for the book: **«هُدًى لِّلنَّاسِ» (Tafsir of Al-Mufassal by Dr. Ahmed Abdel Moneim)**.

### Allowed API & Interface:
Only use these functions (defined in `/template.typ`):
- `#import "/template.typ": *` (MUST be the first line)
- `#quran[﴿آية قرانية﴾]` for Quranic verses.
- `#hadith[نص حديث]` for Hadiths/Athar.
- `#separator` for section breaks if needed.

### Strict Syntax & Typst Rules:
1. **CRITICAL - No Raw Asterisks:** NEVER use `*` inside or between Quranic verses (Typst parses `*` as bold delimiter and throws `unclosed delimiter`). Use `۝` or a simple space as verse endings.
2. **Bold Syntax:** Use single asterisks `*text*` for bold. NEVER use Markdown `**text**` (it causes `warning: no text within stars`).
3. **No Audiovisual Noise:** Completely remove TV cues like `[شارة البرنامج]`, `[شارة الختام]`, production credits, and do NOT write `د. أحمد عبد المنعم:`.
4. **100% Verbatim:** Keep the lecturer's exact spoken words and natural Egyptian conversational tone. Do NOT summarize, formalize dialect into MSA, or invent sections/headings.

### Golden Few-Shot Reference (Your output MUST follow this exact structure):
```typst
#import "/template.typ": *

== المجلس الثاني: [عنوان المجلس والآيات]

السلام عليكم ورحمة الله وبركاته، بسم الله والصلاة والسلام على رسول الله...
[Verbatim speech continues here with #quran[...] and #hadith[...] properly wrapped]

#v(1em)
#line(length: 100%, stroke: 0.5pt + luma(180))
#v(0.5em)
```

### Output:
Return ONLY the raw Typst code block. No explanations, no introductory or concluding remarks.

---

### Raw Transcript to Process:
[PASTE YOUR NEW RAW TRANSCRIPT HERE]
