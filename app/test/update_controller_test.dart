import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda_reader/models/update_manifest.dart';
import 'package:huda_reader/services/update_service.dart';
import 'package:huda_reader/state/update_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeUpdateService extends UpdateService {
  FakeUpdateService() : super(channel: const MethodChannel('test/huda_update'));

  InstalledAppInfo info = const InstalledAppInfo(
    versionCode: 2,
    versionName: '1.0.1',
  );
  String abi = 'arm64-v8a';
  Object? versionInfoError;
  Object? abiError;
  Object? fetchError;
  UpdateManifest? manifest;
  int fetchCount = 0;
  Object? downloadError;
  File? downloadFile;
  Object? installError;
  InstallOutcome installOutcome = InstallOutcome.started;
  String? lastInstallSha256;
  bool openedPermissionSettings = false;

  @override
  Future<InstalledAppInfo> installedAppInfo() async {
    final error = versionInfoError;
    if (error != null) throw error;
    return info;
  }

  @override
  Future<String> deviceAbi() async {
    final error = abiError;
    if (error != null) throw error;
    return abi;
  }

  @override
  Future<UpdateManifest> fetchManifest() async {
    fetchCount += 1;
    final error = fetchError;
    if (error != null) throw error;
    return manifest!;
  }

  @override
  Future<File> downloadApk(
    UpdateApk apk, {
    void Function(double? progress)? onProgress,
  }) async {
    final error = downloadError;
    if (error != null) throw error;
    onProgress?.call(0.5);
    onProgress?.call(1);
    return downloadFile ?? File('/tmp/huda-update-test-missing.apk');
  }

  @override
  Future<InstallOutcome> installApk(String path, {String? sha256}) async {
    lastInstallSha256 = sha256;
    final error = installError;
    if (error != null) throw error;
    return installOutcome;
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    openedPermissionSettings = true;
  }
}

UpdateManifest manifest({int arm64VersionCode = 2003, String? abi}) {
  return UpdateManifest.parse(
    jsonEncode({
      'schema': 1,
      'versionCode': 3,
      'versionName': '1.0.2',
      'notes': 'إصلاحات',
      'publishedAt': '2026-12-17T00:00:00Z',
      'apks': {
        abi ?? 'arm64-v8a': {
          'url': 'https://example.test/arm64.apk',
          'sha256': 'AA',
          'size': 123,
          'versionCode': arm64VersionCode,
        },
      },
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeUpdateService service;
  late UpdateController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    service = FakeUpdateService()..manifest = manifest();
    controller = UpdateController(service: service);
  });

  tearDown(() {
    controller.dispose();
  });

  test('offers a newer update for the device ABI', () async {
    await controller.check();
    expect(controller.phase, UpdatePhase.available);
    expect(controller.hasPendingUpdate, isTrue);
    expect(controller.latestVersionCode, 2003);
  });

  test('reports up to date when the per-ABI code is not newer', () async {
    service.info = const InstalledAppInfo(
      versionCode: 2003,
      versionName: '1.0.2',
    );
    await controller.check();
    expect(controller.phase, UpdatePhase.upToDate);
    expect(controller.hasPendingUpdate, isFalse);
  });

  test('skips a version and hides it on later checks', () async {
    await controller.check();
    expect(controller.phase, UpdatePhase.available);

    await controller.skip();
    expect(controller.phase, UpdatePhase.upToDate);

    await controller.check();
    expect(controller.phase, UpdatePhase.upToDate);
    expect(controller.hasPendingUpdate, isFalse);
  });

  test('reports a missing device ABI as an error', () async {
    service.abi = 'x86_64';
    await controller.check();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.noApkForDevice);
  });

  test('records the last check even when a silent check fails', () async {
    service.fetchError = Exception('offline');
    await controller.autoCheck();
    expect(controller.phase, UpdatePhase.idle);
    expect(service.fetchCount, 1);

    service.fetchError = null;
    await controller.autoCheck();
    expect(service.fetchCount, 1);
  });

  test('maps download failures and checksum mismatches', () async {
    await controller.check();
    expect(controller.phase, UpdatePhase.available);

    service.downloadError = Exception('network');
    await controller.download();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.downloadFailed);
    expect(controller.downloadedPath, isNull);

    service.downloadError = const ChecksumException('bad hash');
    await controller.download();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.checksumMismatch);
    expect(controller.downloadedPath, isNull);
  });

  test('downloads, installs, and handles the permission requirement', () async {
    await controller.check();
    await controller.download();
    expect(controller.phase, UpdatePhase.ready);
    expect(controller.downloadedPath, isNotNull);
    expect(controller.downloadedBytes, 123);

    service.installOutcome = InstallOutcome.permissionRequired;
    final outcome = await controller.install();
    expect(outcome, InstallOutcome.permissionRequired);
    expect(controller.phase, UpdatePhase.ready);
    expect(service.lastInstallSha256, 'aa');

    service.installOutcome = InstallOutcome.started;
    final started = await controller.install();
    expect(started, InstallOutcome.started);
  });

  test('maps install exceptions to installFailed', () async {
    await controller.check();
    await controller.download();
    service.installError = PlatformException(code: 'INSTALL_FAILED');

    final outcome = await controller.install();
    expect(outcome, InstallOutcome.failed);
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.installFailed);
  });

  test('surfaces install failures reported back by Android', () async {
    await controller.check();
    await controller.download();
    expect(controller.phase, UpdatePhase.ready);

    service.onInstallResult?.call(
      const InstallResult(success: false, status: 2, message: 'blocked'),
    );
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.installFailed);
    expect(controller.errorDetail, 'blocked');
  });

  test('version info failure can be retried by a later check', () async {
    service.versionInfoError = StateError('no package info');
    await controller.init();
    expect(controller.phase, UpdatePhase.error);
    expect(controller.errorKind, UpdateError.versionInfoFailed);

    service.versionInfoError = null;
    await controller.check();
    expect(controller.phase, UpdatePhase.available);
  });

  test('deletes a downloaded APK when the update is skipped', () async {
    final dir = Directory.systemTemp.createTempSync('huda-update-test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/update.apk')..writeAsStringSync('apk');
    service.downloadFile = file;

    await controller.check();
    await controller.download();
    expect(controller.phase, UpdatePhase.ready);
    expect(controller.downloadedPath, file.path);

    await controller.skip();
    expect(controller.phase, UpdatePhase.upToDate);
    expect(controller.downloadedPath, isNull);
    expect(file.existsSync(), isFalse);
  });
}
