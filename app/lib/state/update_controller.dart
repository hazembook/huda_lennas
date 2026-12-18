import 'dart:io';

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
    : _service = service ?? UpdateService() {
    _service.onInstallResult = _handleInstallResult;
    _service.startListeningInstallResults();
  }

  static const _skippedVersionKey = 'update_skipped_version';
  static const _lastCheckKey = 'update_last_check_ms';
  static const _autoCheckInterval = Duration(hours: 24);

  final UpdateService _service;

  InstalledAppInfo? installed;
  UpdateManifest? manifest;
  UpdatePhase phase = UpdatePhase.idle;
  UpdateError errorKind = UpdateError.none;
  String? errorDetail;
  double? progress;
  int downloadedBytes = 0;
  double? bytesPerSecond;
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
    try {
      final prefs = await SharedPreferences.getInstance();
      _skippedVersionCode = prefs.getInt(_skippedVersionKey);
      final lastCheckMs = prefs.getInt(_lastCheckKey);
      if (lastCheckMs != null) {
        _lastCheck = DateTime.fromMillisecondsSinceEpoch(lastCheckMs);
      }
      installed = await _service.installedAppInfo();
      _abi = await _service.deviceAbi();
      if (errorKind == UpdateError.versionInfoFailed) {
        _clearError();
        phase = UpdatePhase.idle;
      }
    } catch (exception) {
      installed = null;
      errorKind = UpdateError.versionInfoFailed;
      errorDetail = '$exception';
      phase = UpdatePhase.error;
      _initFuture = null;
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
    if (installed == null) {
      if (!silent) {
        errorKind = UpdateError.versionInfoFailed;
        phase = UpdatePhase.error;
        notifyListeners();
      }
      return;
    }

    _checking = true;
    phase = UpdatePhase.checking;
    _clearError();
    notifyListeners();

    try {
      final result = await _service.fetchManifest();
      manifest = result;
      final apk = result.apkForAbi(_abi ?? '');
      if (apk == null) {
        await _clearDownloadedApk();
        errorKind = UpdateError.noApkForDevice;
        phase = UpdatePhase.error;
      } else if (apk.versionCode <= currentVersionCode) {
        phase = UpdatePhase.upToDate;
        await _clearDownloadedApk();
      } else if (apk.versionCode == _skippedVersionCode) {
        phase = UpdatePhase.upToDate;
        await _clearDownloadedApk();
      } else {
        await _clearDownloadedApk();
        phase = UpdatePhase.available;
      }
    } catch (exception) {
      if (silent) {
        phase = UpdatePhase.idle;
        _clearError();
      } else {
        errorKind = UpdateError.checkFailed;
        errorDetail = '$exception';
        phase = UpdatePhase.error;
      }
    } finally {
      await _saveLastCheck();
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
      errorKind = UpdateError.noApkForDevice;
      errorDetail =
          'No APK is published for this device (${_abi ?? 'unknown ABI'})';
      phase = UpdatePhase.error;
      notifyListeners();
      return;
    }
    _apk = apk;
    downloadedPath = null;

    phase = UpdatePhase.downloading;
    progress = null;
    downloadedBytes = 0;
    bytesPerSecond = null;
    _clearError();
    notifyListeners();

    final stopwatch = Stopwatch()..start();
    try {
      final file = await _service.downloadApk(
        apk,
        onProgress: (value) {
          progress = value;
          if (value != null && apk.size > 0) {
            downloadedBytes = (value * apk.size).round().clamp(0, apk.size);
            final seconds = stopwatch.elapsedMilliseconds / 1000;
            if (seconds >= 0.2) {
              bytesPerSecond = downloadedBytes / seconds;
            }
          }
          notifyListeners();
        },
      );
      downloadedPath = file.path;
      downloadedBytes = apk.size;
      bytesPerSecond = null;
      phase = UpdatePhase.ready;
    } on ChecksumException catch (exception) {
      _apk = null;
      downloadedPath = null;
      downloadedBytes = 0;
      bytesPerSecond = null;
      errorKind = UpdateError.checksumMismatch;
      errorDetail = '$exception';
      phase = UpdatePhase.error;
    } catch (exception) {
      _apk = null;
      downloadedPath = null;
      downloadedBytes = 0;
      bytesPerSecond = null;
      errorKind = UpdateError.downloadFailed;
      errorDetail = '$exception';
      phase = UpdatePhase.error;
    } finally {
      stopwatch.stop();
      progress = null;
      notifyListeners();
    }
  }

  Future<InstallOutcome> install() async {
    final path = downloadedPath;
    if (path == null) {
      errorKind = UpdateError.installFailed;
      errorDetail = 'No downloaded APK';
      phase = UpdatePhase.error;
      notifyListeners();
      return InstallOutcome.failed;
    }
    _clearError();
    notifyListeners();

    try {
      final outcome = await _service.installApk(path, sha256: _apk?.sha256);
      if (outcome == InstallOutcome.permissionRequired) {
        phase = UpdatePhase.ready;
      }
      return outcome;
    } catch (exception) {
      errorKind = UpdateError.installFailed;
      errorDetail = '$exception';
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
    await _clearDownloadedApk();
    _clearError();
    phase = UpdatePhase.upToDate;
    notifyListeners();
  }

  void _handleInstallResult(InstallResult result) {
    if (result.success) return;
    errorKind = UpdateError.installFailed;
    errorDetail = result.message ?? 'Install status ${result.status}';
    phase = UpdatePhase.error;
    notifyListeners();
  }

  void _clearError() {
    errorKind = UpdateError.none;
    errorDetail = null;
  }

  Future<void> _saveLastCheck() async {
    _lastCheck = DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastCheckKey, _lastCheck!.millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _clearDownloadedApk() async {
    final path = downloadedPath;
    downloadedPath = null;
    downloadedBytes = 0;
    bytesPerSecond = null;
    _apk = null;
    if (path == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } catch (_) {}
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
