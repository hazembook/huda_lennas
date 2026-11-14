import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/catalog.dart';
import 'audio_store.dart';

const _mediaChannel = MethodChannel('com.huda.reader/media');

class DownloadResult {
  const DownloadResult({required this.path, required this.inSafFolder});

  final String path;
  final bool inSafFolder;
}

class AudioDownloader {
  Future<DownloadResult> download(
    EpisodeInfo episode,
    Directory internalDir, {
    required bool preferSafFolder,
    void Function(double? progress)? onProgress,
  }) async {
    if (episode.audioUrls.isEmpty) {
      throw StateError('No download URLs configured for ${episode.id}');
    }

    Object? lastError;
    for (final rawUrl in episode.audioUrls) {
      try {
        return await _downloadFromUrl(
          rawUrl,
          episode,
          internalDir,
          preferSafFolder: preferSafFolder,
          onProgress: onProgress,
        );
      } catch (err) {
        lastError = err;
        onProgress?.call(null);
      }
    }
    throw lastError!;
  }

  Future<DownloadResult> _downloadFromUrl(
    String rawUrl,
    EpisodeInfo episode,
    Directory internalDir, {
    required bool preferSafFolder,
    void Function(double? progress)? onProgress,
  }) async {
    final parsed = Uri.parse(rawUrl);
    final uri = parsed.scheme == 'http'
        ? parsed.replace(scheme: 'https')
        : parsed;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    final tempDir = await getTemporaryDirectory();
    File? partFile;
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}', uri: uri);
      }
      final mime = res.headers.contentType?.mimeType.toLowerCase() ?? '';
      if (mime.startsWith('text/') || mime == 'application/xml') {
        throw HttpException('Unexpected content-type: $mime', uri: uri);
      }

      final extCandidate = p.extension(uri.path).toLowerCase();
      final ext = audioExtensions.contains(extCandidate)
          ? extCandidate
          : (mime == 'audio/mp4' || mime == 'audio/x-m4a' ? '.m4a' : '.mp3');
      final fileName = '${episode.number}$ext';
      partFile = File(
        p.join(tempDir.path, '${episode.id.replaceAll('/', '_')}$ext.part'),
      );

      final sink = partFile.openWrite();
      var received = 0;
      final totalBytes = res.contentLength;
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            onProgress?.call((received / totalBytes).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received == 0) {
        throw const FileSystemException('Downloaded file is empty');
      }

      if (preferSafFolder) {
        onProgress?.call(null);
        final safUri = await _mediaChannel.invokeMethod<String>(
          'saveDownloadToSaf',
          {
            'surahId': episode.surahId,
            'fileName': fileName,
            'mimeType': ext == '.m4a' ? 'audio/mp4' : 'audio/mpeg',
            'tempPath': partFile.path,
          },
        );
        if (safUri != null && safUri.isNotEmpty) {
          return DownloadResult(path: safUri, inSafFolder: true);
        }
      }

      for (final existing in internalDir.listSync().whereType<File>()) {
        if (p.basenameWithoutExtension(existing.path) == episode.number) {
          await existing.delete();
        }
      }
      final dest = p.join(internalDir.path, fileName);
      await partFile.copy(dest);
      return DownloadResult(path: dest, inSafFolder: false);
    } finally {
      client.close(force: true);
      if (partFile != null && partFile.existsSync()) {
        await partFile.delete();
      }
    }
  }
}
