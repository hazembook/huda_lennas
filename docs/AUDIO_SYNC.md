# Audio Sync Experiment

Status: working on branch `experiment/audio-sync`; all three Al-Hadid episodes
(`01`, `02`, `03`) have word timings, a web reader, and an offline Android app.

## What was proven

- YouTube's `ar-orig` automatic captions provide usable **word-level**
  timestamps for these lectures.
- The canonical RAW transcript can be aligned to those timestamps without
  changing a single displayed word.
- A standalone RTL web reader can highlight the current word, seek when a
  word is clicked, follow the audio automatically, and change speed.
- A native Android app can bundle the same timings and play audio files
  imported from the user's device, entirely offline.
- No Whisper/CTC step is needed for the first pass.

All three Al-Hadid episodes:

| Episode | Content | Display words | Exact | Fuzzy | Interpolated | Longest run |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | 42:12 | 5,542 | 92.5% | 266 | 147 (2.7%) | 7 |
| 02 | 32:41 | 4,222 | 92.5% | 223 | 92 (2.2%) | 5 |
| 03 | 37:35 | 4,735 | 91.7% | 292 | 99 (2.1%) | 8 |

The match rate is stable across the three episodes, and the longest
interpolated run is 8 words. All three timing files pass word-coverage,
monotonicity, and RAW-text checks.

## Architecture

1. **Display text:** each `RAWs/surahs/57-alhadid/<episode>.txt` is canonical.
   The reader never displays the YouTube caption text.
2. **Timing layer:** YouTube `ar-orig` captions (`json3`) supply word starts.
3. **Alignment:** caption words are normalized with the same rules as
   `scripts/verify_fidelity.py`, matched to RAW words, and short gaps are
   filled with a small fuzzy DP. Unmatched RAW words are interpolated between
   their neighbours.
4. **Timing JSON:** `sync/57-alhadid/{01,02,03}.json` are platform-neutral. They
   contain the display words, paragraph/list ranges, timings, and alignment
   stats.
5. **Readers:** `scripts/build_reader.py` turns the JSON into a standalone
   HTML reader. The Flutter app (`app/`) consumes the same JSON natively and
   plays user-supplied audio files.

The RAW transcript is still the source of truth. Regenerating the JSON does not
alter the RAW or the Typst episode.

## Files

| Path | Purpose |
| --- | --- |
| `scripts/align_youtube.py` | Fetch/load captions, align to RAW, write timing JSON |
| `scripts/build_reader.py` | Build the standalone HTML reader |
| `scripts/serve_reader.py` | Preview server with HTTP Range support |
| `scripts/build_app_assets.py` | Copy timings into the Flutter app and write its catalog |
| `scripts/build_apk.sh` | Build the Android APKs |
| `app/` | Flutter offline reader (Android) |
| `app/lib/l10n/app_ar.arb` | Arabic UI strings (gen_l10n) |
| `sync/57-alhadid/{01,02,03}.json` | Word timings for the three episodes (committed) |
| `audio/57-alhadid/{01,02,03}.m4a` | Local audio (gitignored) |
| `sync/captions/*.json3` | Caption cache (gitignored) |
| `dist/reader/57-alhadid/{01,02,03}.html` | Built readers (gitignored) |
| `dist/reader/index.html` | Generated episode index (gitignored) |

## Reproduction

### 1. Audio (local only)

```bash
mkdir -p audio/57-alhadid
yt-dlp -f bestaudio --no-playlist \
  -o "audio/57-alhadid/01.%(ext)s" \
  "https://www.youtube.com/watch?v=QTLjAo0ZRMU"

# YouTube usually downloads .webm/opus; transcode to a small mono AAC file.
ffmpeg -y -i audio/57-alhadid/01.webm -ac 1 -c:a aac -b:a 48k \
  -movflags +faststart audio/57-alhadid/01.m4a
rm audio/57-alhadid/01.webm
```

`audio/` is gitignored. Confirm permission/hosting before publishing any audio.
The three local files are about 16 MB, 12 MB, and 14 MB at 48 kbps mono; repeat
the same steps for `02` and `03` with the video IDs below.

### 2. Align

```bash
python3 scripts/align_youtube.py --episode 57-alhadid/01 --video-id QTLjAo0ZRMU
```

If the caption cache is missing, the script calls `yt-dlp` to fetch
`ar-orig` captions into `sync/captions/` (gitignored). Use `--no-fetch` to
fail instead, or `--captions <path>` to supply a file.

The Al-Hadid video mapping is:

| Episode | Video |
| --- | --- |
| 01 | `QTLjAo0ZRMU` |
| 02 | `ckoec8cPsbU` |
| 03 | `C0js_7U93DA` |

### 3. Build the readers

```bash
python3 scripts/build_reader.py --all
```

This builds `dist/reader/57-alhadid/01.html`, `02.html`, `03.html`, and the
index at `dist/reader/index.html`. To build a single episode:

```bash
python3 scripts/build_reader.py --episode 57-alhadid/01
```

### 4. Preview

```bash
python3 scripts/serve_reader.py
```

Open `http://127.0.0.1:8080/dist/reader/index.html`, or a specific episode at
`http://127.0.0.1:8080/dist/reader/57-alhadid/01.html`.

Use a Range-capable server (as above). Opening the HTML directly from disk also
works; plain `python3 -m http.server` does **not** support Range, so the audio
element cannot seek.

From a phone on the same network, either forward the port over SSH:

```bash
ssh -L 8080:127.0.0.1:8080 hazem@192.168.1.138
```

then open `http://127.0.0.1:8080/dist/reader/index.html`, or bind the
server to the LAN with `--bind 0.0.0.0` and open
`http://192.168.1.138:8080/dist/reader/index.html` (temporarily exposes
the repository on the local network).

## Android offline app

The Flutter app in `app/` is the phone-first reader. It bundles the canonical
text and word timings, but **not** the audio. The user imports the audio files
once from device storage; they are copied into the app's private documents
directory and played locally.

### Build and install

```bash
bash scripts/build_apk.sh
```

Outputs:

- `dist/huda-reader-arm64-v8a.apk` (most phones, ~20 MB)
- `dist/huda-reader-armeabi-v7a.apk` (older 32-bit phones, ~17 MB)

Transfer to the phone and open the APK:

```bash
rsync -avP dist/huda-reader-arm64-v8a.apk \
  nova5t:~/storage/shared/Temp/huda-reader-arm64-v8a.apk
ssh nova5t 'termux-open ~/storage/shared/Temp/huda-reader-arm64-v8a.apk'
```

The APK is signed with the local debug key, which is fine for sideloading.
Android will ask to allow installing from the file manager/Termux.

`scripts/build_apk.sh` regenerates `app/assets/catalog.json` and
`app/assets/sync/` from the canonical timings in `sync/` before compiling. Do
not edit the copies in `app/assets/` by hand; they are gitignored. Run the
script once after a fresh checkout before `flutter run` or `flutter test`.

### Importing audio

Name the files by episode number (`01.m4a`, `02.m4a`, `03.m4a`) or include the
episode number anywhere in the name (`57-alhadid-02.m4a`). Arabic ordinals
(`المجلس الثالث`) also work. The app matches each file, copies it into app
storage, checks its duration against the timing data, and warns if it is
shorter than expected.

If auto-matching is ambiguous, the import dialog lets you assign each file to
an episode or ignore it. Long-press an episode card to replace or delete its
audio. No network permission is requested; the app works in airplane mode.

### Localization

UI strings live in `app/lib/l10n/app_ar.arb` and are generated by Flutter's
`gen_l10n`. Arabic is the only locale for now because the book content is
Arabic; adding `app_en.arb` and a language toggle is straightforward if an
English interface is needed later. The About dialog exposes the bundled Amiri
font license (`app/assets/fonts/OFL.txt`).

## JSON shape

```json
{
  "version": 1,
  "episode": "57-alhadid/01",
  "title": "المجلس الأول: تفسير صدر سورة الحديد (الآيات 1 – 11)",
  "video_id": "QTLjAo0ZRMU",
  "audio": "audio/57-alhadid/01.m4a",
  "caption_source": "youtube:ar-orig",
  "content_start": 6.08,
  "content_end": 2532.44,
  "stats": { "...": "..." },
  "paragraphs": [
    { "type": "p", "start": 0, "end": 45 },
    { "type": "li", "start": 45, "end": 49 }
  ],
  "words": [
    { "text": "السلام", "start": 6.08, "end": 6.44, "alignable": true }
  ]
}
```

- `paragraphs` are ranges into `words`. `type` is `p` or `li`.
- `words` preserves the RAW spelling, diacritics, and attached punctuation.
- `alignable: false` marks standalone Quranic pause marks and `*` verse
  separators. They are kept for display but are not highlight targets.
- The reader renders a `*` token as `۝`, matching the typeset convention.

## Alignment notes

- Caption cues overlap (each line stays on screen while later lines appear).
  The script keeps the event order and sets each word's end to the next word's
  start, which removes non-monotonic boundaries.
- Exact matching uses `difflib.SequenceMatcher`. Each unmatched gap is aligned
  with Needleman-Wunsch; near-identical words (similarity ≥ 0.55) may pair,
  unrelated words are cheaper to insert/delete.
- Unmatched RAW words are linearly interpolated between known neighbours.
  This is why a missing Quran span can highlight several words quickly.
- No per-word confidence or forced alignment yet. Whisper/CTC remains a
  fallback for episodes with missing or poor captions.

## Known limitations

- Auto-caption timings can drift by a fraction of a second; the reader is a
  reading aid, not a precise subtitling source.
- Quranic spans are sometimes garbled or skipped by the captions. The displayed
  text is still correct, but those words may be interpolated.
- Paragraphs are RAW lines; there is no sentence segmentation or speaker
  diarization.
- The reader starts at the first RAW word (6.08s), so the program intro is
  skipped.
- The full-playlist storage budget is not measured yet. The Android app keeps
  imported audio in its private storage, so the user decides how many episodes
  to keep on the device.

## Delivery targets

The timing JSON is the reusable asset, and two readers consume it:

1. **Android app (`app/`, primary):** bundles text and timings, plays
   user-imported audio offline, supports background playback and lock-screen
   controls.
2. **Web reader (`dist/reader`, reference):** serves the same data for desktop
   review and preview; it is not the phone delivery path because browsers are
   unreliable for persistent local audio on Android.

For the full book, the playlist has 61 videos (~36.8 hours). At 48 kbps mono,
the audio is roughly 800 MB; caption availability needs to be checked before
scaling.
