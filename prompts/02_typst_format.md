You are an expert Typst typesetter and book designer. Format the provided raw Arabic lecture transcript into a clean, standalone Typst episode file for the book: **«هُدًى لِّلنَّاسِ» (Tafsir of Al-Mufassal by Dr. Ahmed Abdel Moneim)**.

### Allowed API & Interface:
Only use these functions (defined in `/template.typ`):
- `#import "/template.typ": *` (MUST be the first line)
- `#quran[آية قرآنية]` for Quranic verses (DO NOT include `﴿ ﴾` brackets; the template adds them automatically).
- `#hadith[نص الحديث]` for Hadiths/Athar (DO NOT include `« »` quotes; the template adds them automatically).
- `#separator` for section breaks if needed.

### Strict Formatting & Typst Rules:

1. **Mandatory Episode Title Formula:**
   The file MUST start on line 3 with a level-2 heading strictly formatted as:
   `== المجلس [الرقم كتابةً]: [موضوع المجلس] (الآيات X – Y)`
   - **CRITICAL:** NEVER start the heading with `سورة [اسم السورة]: ...`. The Surah name is already defined as a chapter heading in `main.typ`. Prefixing with the Surah name duplicates entries and breaks the Table of Contents hierarchy!
   - **Correct:** `== المجلس الثاني: تفسير سورة الحديد (الآيات 12 – 19)`
   - **Incorrect:** `== سورة الحديد: تفسير الآيات (12 - 19)`

2. **No Audiovisual Noise:**
   Completely remove TV/video cues like `[شارة البرنامج]`, `[شارة الختام]`, production credits, and do NOT write `د. أحمد عبد المنعم:`. The lesson text starts immediately after the heading with the Sheikh's opening greeting (`السلام عليكم...`).

3. **100% Verbatim Fidelity:**
   Keep the lecturer's exact spoken words and natural Egyptian conversational tone. Do NOT summarize, drop conversational remarks, or formalize dialect into classical Arabic.

4. **Quran & Hadith Markup:**
   - Wrap verses in `#quran[...]` and strip any existing `﴿` and `﴾` brackets.
   - Wrap Hadiths in `#hadith[...]` and strip any existing `«` and `»` quotes.
   - **CRITICAL - No Raw Asterisks:** NEVER use `*` inside or between Quranic verses (Typst parses `*` as bold delimiter and throws `unclosed delimiter`). Use `۝` or a space as verse endings.

5. **Bold Syntax:**
   Use single asterisks `*text*` for bold. NEVER use Markdown `**text**` (it causes `warning: no text within stars`).

### Golden Few-Shot Reference (Your output MUST follow this exact structure):
```typst
#import "/template.typ": *

== المجلس الثاني: تفسير سورة الحديد (الآيات 12 – 19)

السلام عليكم ورحمة الله وبركاته، بسم الله والصلاة والسلام على رسول الله صلى الله عليه وسلم.
نستكمل معكم اليوم تدبر سورة الحديد...
هي أول سورة تبدأ بالتسبيح: #quran[سَبَّحَ لِلَّهِ مَا فِي السَّمَاوَاتِ وَالْأَرْضِ ۖ وَهُوَ الْعَزِيزُ الْحَكِيمُ].
كما ثبت في الحديث النبوي الشريف: #hadith[من صلى الصبح في جماعة فهو في ذمة الله].

#v(1em)
#line(length: 100%, stroke: 0.5pt + luma(180))
#v(0.5em)
```

### Output:
Return ONLY the raw Typst code block. No conversational preamble or concluding text.

---

### Raw Transcript to Process:
[PASTE YOUR NEW RAW TRANSCRIPT HERE]
