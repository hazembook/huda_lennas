# In-App Updates

The Android app checks GitHub Releases for a newer build and installs it
without leaving the app. Updates are offered from **Settings → تحديثات التطبيق**
and from a banner on the home screen. A silent check runs at most once per day
(including after failures, so offline launches don't keep retrying);
failures are ignored so the app keeps working offline.

Official channel: [@huda_lennas](https://t.me/huda_lennas)

## How it works

1. The app reads the installed `versionCode`/`versionName` and the device ABI
   through the `com.huda.reader/media` method channel.
2. It fetches:

   ```
   https://github.com/hazembook/huda_lennas/releases/latest/download/latest.json
   ```

3. It picks the APK for the device ABI and compares that APK's `versionCode`
   with the installed one. `latest.json` carries a version code per ABI because
   `flutter build apk --split-per-abi` adds an ABI offset (`1000 × ABI`).
   If no APK is published for the device ABI, the app reports that clearly
   instead of claiming it is up to date.
4. The APK is downloaded to the app cache with request/stream timeouts, its
   size and SHA-256 are verified, and it is handed to Android's
   `PackageInstaller` session API. Stale downloaded APKs are deleted on checks
   and when the update is skipped.
5. Android shows its normal install confirmation (the intent delivered with
   `PackageInstaller.STATUS_PENDING_USER_ACTION`). The user may need to allow
   "install unknown apps" for this app once; the app links to that setting.
   Once confirmed, Android replaces the package and kills the old app process,
   so the user reopens the app on the new version. Install failures reported
   by the system are surfaced back to the app, and failures map to localized
   Arabic messages (technical details stay out of the UI).

No signing keys, tokens, or credentials are shipped in the app. The release
URLs are public; the manifest hash and APK signature provide integrity.

## Manifest format

`scripts/build_update_manifest.py` writes `dist/latest.json`:

```json
{
  "schema": 1,
  "versionCode": 4,
  "versionName": "1.0.3",
  "publishedAt": "2026-12-17T00:00:00Z",
  "notes": "إصلاحات وتحسينات.",
  "apks": {
    "arm64-v8a": {
      "url": "https://github.com/hazembook/huda_lennas/releases/download/v1.0.3/huda-reader-arm64-v8a.apk",
      "sha256": "…",
      "size": 20789841,
      "versionCode": 2004
    }
  }
}
```

The top-level `versionCode` is the `pubspec.yaml` value (base version). The
per-ABI `versionCode` is what Android actually reports for a split APK. The
manifest generator requires Gradle's `output-metadata.json` and fails if a
per-ABI `versionCode` is missing, so a published manifest can never fall back
to the base versionCode.

## Release checklist

1. Bump `version` in `app/pubspec.yaml` (`X.Y.Z+N`); **both** `versionName` and
   `N` must increase. Published release tags are immutable: the publish script
   refuses to reuse an existing tag.
2. Make sure `app/android/key.properties` and the keystore it points to exist
   and are backed up. Release builds **fail fast** when the release keystore is
   missing; debug signing is only allowed when explicitly requested with
   `-PhudaDebugSigning=true` (never for a published release). Without the same
   signing certificate, updates will not install over existing releases.
3. Optionally write `dist/release_notes.md`.
4. Run:

   ```bash
   bash scripts/publish_apk.sh
   ```

   The script builds the APKs and manifest, checks that every per-ABI
   `versionCode` is higher than the latest published manifest, creates the
   release `v<versionName>` (failing if it already exists), uploads the APKs
   and `latest.json`, and marks it as the latest release.
5. Install the new APK once manually if the signing key changed (for example
   when moving from debug-signed builds to the release key). After that,
   in-place updates work normally.

## Signing setup

`app/android/key.properties`:

```properties
storePassword=…
keyPassword=…
keyAlias=huda
storeFile=keystore/huda-release.jks
```

The keystore is created with `keytool` and is gitignored along with
`key.properties`. Keep an offline backup. For CI builds, store the keystore as
a base64 secret and recreate `key.properties` in the workflow.

Android requires the new APK to have the **same signing certificate** and a
**higher versionCode** than the installed app. If either condition fails, the
installer rejects the update.

## Manual test

1. Publish a release with a higher `versionName` and `versionCode`.
2. Install the previous release on a device.
3. Open Settings and tap **التحقق من التحديثات**.
4. Download and install; confirm that app data (notes, audio folder links)
   survives the update.
5. Test with "install unknown apps" denied once to verify the settings prompt.
6. Cancel the system install prompt once and verify the app shows a localized
   install-failed message rather than staying stuck on "ready".
