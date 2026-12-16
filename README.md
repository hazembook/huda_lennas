# هُدًى لِّلنَّاسِ

Tafsir of Al-Mufassal by Dr. Ahmed Abdel Moneim — a Typst book and an
offline, audio-synced Android reader.

- **Official Telegram channel:** [هدى للناس — @huda_lennas](https://t.me/huda_lennas)
- **Android releases:** https://github.com/hazembook/huda_lennas/releases

- **Book:** `main.typ`, `template.typ`, `surahs/`, built with Typst.
- **Android app:** `app/`, a Flutter reader that bundles the text and word
  timings and plays audio imported or downloaded on the device.
- **Audio alignment:** `sync/`, `scripts/align_youtube.py`, `scripts/build_app_assets.py`.

## Build the book

```bash
bash build.sh
```

Outputs PDFs in `dist/`.

## Build the Android app

```bash
bash scripts/build_apk.sh
```

The script generates `app/assets/` from `sync/`, builds split APKs for
`arm64-v8a`, `armeabi-v7a`, and `x86_64`, writes them to `dist/`, and
generates `dist/latest.json` for the in-app updater.

## Publish an app release (in-app updates)

1. Bump the app version in `app/pubspec.yaml`. Both `versionName` and the
   Android `versionCode` (`+N`) must increase on every release — published
   release tags are never overwritten:

   ```yaml
   version: 1.0.3+4
   ```

2. Optionally write release notes to `dist/release_notes.md`.
3. Publish:

   ```bash
   bash scripts/publish_apk.sh
   ```

This builds the APKs, checks the new per-ABI `versionCode` is higher than the
latest published manifest, creates the GitHub release `v<versionName>`, uploads
the APKs and `latest.json`, and marks it as the latest release. Installed
apps check
`https://github.com/hazembook/huda_lennas/releases/latest/download/latest.json`
and offer the update in Settings or on the home screen.

See [`docs/UPDATES.md`](docs/UPDATES.md) for the manifest format, signing
requirements, and release checklist.

## Signing

Release builds read `app/android/key.properties` and the keystore it points
to. Both are gitignored. **Back up the keystore and its passwords** — losing
them means existing users cannot receive in-place updates. Release builds fail
fast if the keystore is missing; for a local test build only, pass
`-PhudaDebugSigning=true` (debug-signed, not publishable).

## Documentation

- [`docs/AUDIO_SYNC.md`](docs/AUDIO_SYNC.md) — timing JSON, alignment, readers.
- [`docs/REVIEW_GUIDE.md`](docs/REVIEW_GUIDE.md) — RAW/Typst fidelity review.
- [`app/README.md`](app/README.md) — Flutter app development.
