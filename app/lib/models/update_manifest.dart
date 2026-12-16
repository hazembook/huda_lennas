import 'dart:convert';

/// One downloadable APK for a specific device ABI.
class UpdateApk {
  const UpdateApk({
    required this.url,
    required this.sha256,
    required this.size,
    required this.versionCode,
  });

  final String url;
  final String sha256;
  final int size;
  final int versionCode;

  factory UpdateApk.fromJson(
    Map<String, dynamic> json, {
    required int fallbackVersionCode,
  }) {
    return UpdateApk(
      url: json['url'] as String,
      sha256: (json['sha256'] as String).toLowerCase(),
      size: (json['size'] as num?)?.toInt() ?? 0,
      versionCode:
          (json['versionCode'] as num?)?.toInt() ?? fallbackVersionCode,
    );
  }
}

/// Release metadata published next to the APKs on GitHub Releases.
class UpdateManifest {
  const UpdateManifest({
    required this.versionCode,
    required this.versionName,
    required this.notes,
    required this.apks,
    this.publishedAt,
  });

  final int versionCode;
  final String versionName;
  final String notes;
  final Map<String, UpdateApk> apks;
  final DateTime? publishedAt;

  bool isNewerThan(int installedVersionCode) =>
      versionCode > installedVersionCode;

  /// Picks the APK matching the device ABI, with a universal fallback.
  UpdateApk? apkForAbi(String abi) {
    final exact = apks[abi];
    if (exact != null) return exact;
    for (final entry in apks.entries) {
      if (abi.startsWith(entry.key) || entry.key.startsWith(abi)) {
        return entry.value;
      }
    }
    return apks['universal'];
  }

  factory UpdateManifest.fromJson(Map<String, dynamic> json) {
    final rawApks = json['apks'] as Map<String, dynamic>? ?? const {};
    final baseVersionCode = (json['versionCode'] as num).toInt();
    return UpdateManifest(
      versionCode: baseVersionCode,
      versionName: json['versionName'] as String,
      notes: (json['notes'] as String?)?.trim() ?? '',
      publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
      apks: {
        for (final entry in rawApks.entries)
          entry.key: UpdateApk.fromJson(
            entry.value as Map<String, dynamic>,
            fallbackVersionCode: baseVersionCode,
          ),
      },
    );
  }

  static UpdateManifest parse(String source) =>
      UpdateManifest.fromJson(jsonDecode(source) as Map<String, dynamic>);
}
