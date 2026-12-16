import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/update_manifest.dart';
import '../services/update_service.dart';

enum UpdatePhase {
  idle,
  checking,
  available,
  downloading,
  ready,
  upToDate,
  error,
}

class UpdateController extends ChangeNotifier {
  UpdateController({UpdateService? service})
    : _service = service ?? UpdateService();

  static const _skippedVersionKey = 'update_skipped_version';
  static const _lastCheckKey = 'update_last_check_ms';
  static const _autoCheckInterval = Duration(hours: 24);

  final UpdateService _service;

  InstalledAppInfo? installed;
  UpdateManifest? manifest;
  UpdatePhase phase = UpdatePhase.idle;
  double? progress;
  String? error;
  String? downloadedPath;

  UpdateApk? _apk;
  String? _abi;
  int? _skippedVersionCode;
  DateTime? _lastCheck;
  bool _initialized = false;
  bool _checking = false;
  Future<void>? _initFuture;

  bool get initialized => _initialized;
  bool get isChecking => phase == UpdatePhase.checking;
  String get currentVersion => installed?.versionName ?? '';
  int get currentVersionCode => installed?.versionCode ?? 0;

  bool get hasPendingUpdate =>
      manifest != null &&
      (phase == UpdatePhase.available ||
          phase == UpdatePhase.downloading ||
          phase == UpdatePhase.ready);

  UpdateApk? get deviceApk => manifest?.apkForAbi(_abi ?? '');

  int get latestVersionCode => deviceApk?.versionCode ?? 0;

  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _skippedVersionCode = prefs.getInt(_skippedVersionKey);
    final lastCheckMs = prefs.getInt(_lastCheckKey);
    if (lastCheckMs != null) {
      _lastCheck = DateTime.fromMillisecondsSinceEpoch(lastCheckMs);
    }
    try {
      installed = await _service.installedAppInfo();
      _abi = await _service.deviceAbi();
    } catch (exception) {
      error = '$exception';
    }
    _initialized = true;
    notifyListeners();
  }

  /// Checks silently at most once per day, ignoring offline failures.
  Future<void> autoCheck() async {
    await init();
    if (installed == null) return;
    final last = _lastCheck;
    if (last != null && DateTime.now().difference(last) < _autoCheckInterval) {
      return;
    }
    await check(silent: true);
  }

  Future<void> check({bool silent = false}) async {
    await init();
    if (_checking) return;
    _checking = true;
    phase = UpdatePhase.checking;
    error = null;
    notifyListeners();

    try {
      final result = await _service.fetchManifest();
      manifest = result;
      await _saveLastCheck();
      final apk = result.apkForAbi(_abi ?? '');
      if (apk == null || apk.versionCode <= currentVersionCode) {
        phase = UpdatePhase.upToDate;
        await _clearDownloadedApk();
      } else if (apk.versionCode == _skippedVersionCode) {
        phase = UpdatePhase.upToDate;
      } else {
        phase = UpdatePhase.available;
      }
    } catch (exception) {
      if (silent) {
        phase = UpdatePhase.idle;
      } else {
        error = '$exception';
        phase = UpdatePhase.error;
      }
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  Future<void> download() async {
    await init();
    final current = manifest;
    if (current == null || phase == UpdatePhase.downloading) return;

    final apk = current.apkForAbi(_abi ?? '');
    if (apk == null) {
      error = 'No APK is published for this device (${_abi ?? 'unknown ABI'})';
      phase = UpdatePhase.error;
      notifyListeners();
      return;
    }
    _apk = apk;

    phase = UpdatePhase.downloading;
    progress = null;
    error = null;
    notifyListeners();

    try {
      final file = await _service.downloadApk(
        apk,
        onProgress: (value) {
          progress = value;
          notifyListeners();
        },
      );
      downloadedPath = file.path;
      phase = UpdatePhase.ready;
    } catch (exception) {
      error = '$exception';
      phase = UpdatePhase.error;
    } finally {
      progress = null;
      notifyListeners();
    }
  }

  Future<InstallOutcome> install() async {
    final path = downloadedPath;
    if (path == null) return InstallOutcome.failed;
    error = null;
    notifyListeners();

    try {
      final outcome = await _service.installApk(path, sha256: _apk?.sha256);
      if (outcome == InstallOutcome.permissionRequired) {
        phase = UpdatePhase.ready;
      }
      return outcome;
    } catch (exception) {
      error = '$exception';
      phase = UpdatePhase.error;
      return InstallOutcome.failed;
    } finally {
      notifyListeners();
    }
  }

  Future<void> openInstallPermissionSettings() =>
      _service.openInstallPermissionSettings();

  Future<void> skip() async {
    final versionCode = latestVersionCode;
    if (versionCode == 0) return;
    _skippedVersionCode = versionCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_skippedVersionKey, versionCode);
    phase = UpdatePhase.upToDate;
    notifyListeners();
  }

  Future<void> _saveLastCheck() async {
    _lastCheck = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastCheckKey, _lastCheck!.millisecondsSinceEpoch);
  }

  Future<void> _clearDownloadedApk() async {
    downloadedPath = null;
    _apk = null;
  }
}
