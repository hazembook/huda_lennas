# Huda Reader (Android)

Offline audio-synced reader for the lectures of «هُدًى لِّلنَّاسِ». The app
bundles the canonical text and word timings; the user imports or downloads the
matching audio. No audio is bundled or uploaded.

## Build

From the repository root:

```bash
bash scripts/build_apk.sh
```

The script copies the canonical timings from `../sync/` into `assets/`, writes
`assets/catalog.json`, builds split APKs into `../dist/`, and generates
`../dist/latest.json` for the in-app updater.

To build and publish a GitHub release (APKs + updater manifest):

```bash
bash scripts/publish_apk.sh
```

Bump `version` in `pubspec.yaml` first; the `+N` part is the Android
`versionCode`. See [`../docs/UPDATES.md`](../docs/UPDATES.md).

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

- `lib/main.dart` — app bootstrap and theme.
- `lib/core/app_scope.dart` — shared controllers (`LibraryController`,
  `PlaybackController`, `AnnotationController`, `UpdateController`).
- `lib/state/` — library/audio, playback, annotations, and updates.
- `lib/services/` — SAF audio storage, downloading, playback handler, and the
  update checker/installer.
- `lib/models/` — catalog, timings, annotations, update manifest.
- `lib/ui/home/` — library, import flow, update banner, episode cards.
- `lib/ui/reader/` — reader, highlighting, playback controls.
- `lib/ui/notes/` — saved notes and highlights.
- `lib/ui/settings/` — storage, reader settings, updates, about.
- `lib/ui/shared/` — import and update dialogs.

See `../docs/AUDIO_SYNC.md` for the timing format, alignment notes, and the
Android delivery details, and `../docs/UPDATES.md` for the release process.
