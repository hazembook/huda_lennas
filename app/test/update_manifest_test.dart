import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda_reader/models/update_manifest.dart';

void main() {
  UpdateManifest manifest() => UpdateManifest.parse(
    jsonEncode({
      'schema': 1,
      'versionCode': 2,
      'versionName': '1.0.1',
      'notes': 'إصلاحات',
      'publishedAt': '2026-12-17T00:00:00Z',
      'apks': {
        'arm64-v8a': {
          'url': 'https://example.test/arm64.apk',
          'sha256': 'AA',
          'size': 123,
          'versionCode': 2002,
        },
        'armeabi-v7a': {
          'url': 'https://example.test/v7a.apk',
          'sha256': 'bb',
          'size': 456,
          'versionCode': 1002,
        },
      },
    }),
  );

  test('parses the per-ABI version codes', () {
    final parsed = manifest();
    expect(parsed.versionCode, 2);
    expect(parsed.versionName, '1.0.1');
    expect(parsed.apkForAbi('arm64-v8a')!.versionCode, 2002);
    expect(parsed.apkForAbi('armeabi-v7a')!.versionCode, 1002);
    expect(parsed.apkForAbi('arm64-v8a')!.sha256, 'aa');
  });

  test('returns null when the device ABI is not published', () {
    expect(manifest().apkForAbi('x86_64'), isNull);
  });

  test('falls back to a universal APK', () {
    final parsed = UpdateManifest.parse(
      jsonEncode({
        'versionCode': 3,
        'versionName': '1.0.2',
        'apks': {
          'universal': {
            'url': 'https://example.test/universal.apk',
            'sha256': 'cc',
            'size': 1,
            'versionCode': 3,
          },
        },
      }),
    );
    expect(parsed.apkForAbi('x86_64')!.versionCode, 3);
  });

  test('missing per-ABI versionCode falls back to the manifest value', () {
    final parsed = UpdateManifest.parse(
      jsonEncode({
        'versionCode': 7,
        'versionName': '1.0.7',
        'apks': {
          'arm64-v8a': {
            'url': 'https://example.test/arm64.apk',
            'sha256': 'dd',
            'size': 1,
          },
        },
      }),
    );
    expect(parsed.apkForAbi('arm64-v8a')!.versionCode, 7);
  });
}
