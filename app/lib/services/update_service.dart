import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/update_manifest.dart';

const _mediaChannel = MethodChannel('com.huda.reader/media');

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionCode,
    required this.versionName,
  });

  final int versionCode;
  final String versionName;
}

enum InstallOutcome { started, permissionRequired, failed }

class UpdateService {
  UpdateService({String? manifestUrl, MethodChannel? channel})
    : manifestUrl = manifestUrl ?? defaultManifestUrl,
      _channel = channel ?? _mediaChannel;

  /// The `latest.json` asset of the newest GitHub release.
  static const String defaultManifestUrl =
      'https://github.com/hazembook/huda-lil-nas/releases/latest/download/latest.json';

  final String manifestUrl;
  final MethodChannel _channel;

  Future<InstalledAppInfo> installedAppInfo() async {
    final map = await _channel.invokeMapMethod<String, dynamic>(
      'getInstalledAppInfo',
    );
    if (map == null) {
      throw StateError('Unable to read the installed app version');
    }
    return InstalledAppInfo(
      versionCode: (map['versionCode'] as num).toInt(),
      versionName: map['versionName'] as String? ?? '',
    );
  }

  Future<String> deviceAbi() async {
    final abi = await _channel.invokeMethod<String>('getDeviceAbi');
    return abi ?? '';
  }

  Future<UpdateManifest> fetchManifest() async {
    final uri = Uri.parse(manifestUrl);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = true;
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      final body = await response.transform(utf8.decoder).join();
      return UpdateManifest.parse(body);
    } finally {
      client.close(force: true);
    }
  }

  Future<File> downloadApk(
    UpdateApk apk, {
    void Function(double? progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'huda-reader-update.apk'));
    if (file.existsSync()) {
      await file.delete();
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(Uri.parse(apk.url));
      request.followRedirects = true;
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'HTTP ${response.statusCode}',
          uri: Uri.parse(apk.url),
        );
      }

      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (apk.size > 0) {
            onProgress?.call((received / apk.size).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received == 0) {
        throw const FileSystemException('Downloaded APK is empty');
      }
      if (apk.size > 0 && received != apk.size) {
        throw FileSystemException(
          'Downloaded APK size mismatch ($received != ${apk.size})',
        );
      }

      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString().toLowerCase() != apk.sha256) {
        throw const FileSystemException('Downloaded APK checksum mismatch');
      }
      onProgress?.call(1);
      return file;
    } catch (_) {
      if (file.existsSync()) {
        await file.delete();
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<InstallOutcome> installApk(String path, {String? sha256}) async {
    try {
      await _channel.invokeMethod<void>('installApk', {
        'path': path,
        'sha256': sha256,
      });
      return InstallOutcome.started;
    } on PlatformException catch (exception) {
      if (exception.code == 'PERMISSION_REQUIRED') {
        return InstallOutcome.permissionRequired;
      }
      rethrow;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    await _channel.invokeMethod<void>('openInstallPermissionSettings');
  }
}
