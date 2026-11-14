# Huda Reader (Android)

Offline audio-synced reader for the lectures of «هُدًى لِّلنَّاسِ». The app
bundles the canonical text and word timings; the user imports the matching
audio files from device storage. No audio is bundled or uploaded.

## Build

From the repository root:

```bash
bash scripts/build_apk.sh
```

The script copies the canonical timings from `../sync/` into `assets/`, writes
`assets/catalog.json`, then builds split APKs into `../dist/`.

## Development

```bash
python3 ../scripts/build_app_assets.py   # generate assets/ from ../sync
flutter pub get
flutter gen-l10n                          # regenerate lib/l10n from lib/l10n/app_ar.arb
dart analyze lib
flutter test
```

`assets/catalog.json` and `assets/sync/` are generated and gitignored; run the
asset script after a fresh checkout or whenever the timings change.

UI strings live in `lib/l10n/app_ar.arb`; edit the ARB file, not the generated
`app_localizations*.dart` files.

## Layout

- `lib/home_page.dart` — library, import flow, episode cards.
- `lib/reader_page.dart` — reader, highlighting, playback controls.
- `lib/library.dart` — catalog loading, filename matching, audio import.
- `lib/models.dart` — catalog/timing models and word lookup.

See `../docs/AUDIO_SYNC.md` for the timing format, alignment notes, and the
Android delivery details.
