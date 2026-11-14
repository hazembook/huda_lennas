import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/annotation.dart';
import 'audio_store.dart';

const _mediaChannel = MethodChannel('com.huda.reader/media');
const _backupJsonName = 'annotations.json';
const _backupMarkdownName = 'فوائدي_وملاحظاتي.md';

class AnnotationStore {
  Future<File> _file() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'notes'));
    await dir.create(recursive: true);
    return File(p.join(dir.path, _backupJsonName));
  }

  Future<List<TextAnnotation>> loadAll() async {
    try {
      final file = await _file();
      if (!file.existsSync()) return [];
      return parseList(await file.readAsString());
    } catch (_) {
      return [];
    }
  }

  List<TextAnnotation> parseList(String rawJson) {
    final decoded = jsonDecode(rawJson) as List<dynamic>;
    return decoded
        .map((e) => TextAnnotation.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveAll(List<TextAnnotation> items) async {
    final file = await _file();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(items.map((e) => e.toJson()).toList()));
    await tmp.rename(file.path);
  }

  Future<SafFolderInfo?> getNotesFolder() async {
    try {
      final raw = await _mediaChannel.invokeMapMethod<String, String>(
        'getSafFolder',
        {'kind': 'notes'},
      );
      if (raw == null || raw['uri'] == null) return null;
      return SafFolderInfo(
        uri: raw['uri']!,
        displayPath: raw['displayPath'] ?? raw['uri']!,
      );
    } catch (_) {
      return null;
    }
  }

  Future<SafFolderInfo?> pickNotesFolder() async {
    final raw = await _mediaChannel.invokeMapMethod<String, String>(
      'pickSafFolder',
      {'kind': 'notes'},
    );
    if (raw == null || raw['uri'] == null) return null;
    return SafFolderInfo(
      uri: raw['uri']!,
      displayPath: raw['displayPath'] ?? raw['uri']!,
    );
  }

  Future<void> clearNotesFolder() async {
    try {
      await _mediaChannel.invokeMethod<void>('clearSafFolder', {
        'kind': 'notes',
      });
    } catch (_) {}
  }

  Future<List<TextAnnotation>> readFolderBackup() async {
    try {
      final raw = await _mediaChannel.invokeMethod<String>('readSafFile', {
        'fileName': _backupJsonName,
      });
      if (raw == null || raw.trim().isEmpty) return [];
      return parseList(raw);
    } catch (_) {
      return [];
    }
  }

  Future<bool> syncToFolder(List<TextAnnotation> items) async {
    try {
      final jsonOk = await _mediaChannel.invokeMethod<bool>('writeSafFile', {
        'fileName': _backupJsonName,
        'mimeType': 'application/json',
        'content': const JsonEncoder.withIndent('  ')
            .convert(items.map((e) => e.toJson()).toList()),
      });
      final mdContent = items.isEmpty
          ? ''
          : '${annotationsToMarkdown(items)}\n';
      final mdOk = await _mediaChannel.invokeMethod<bool>('writeSafFile', {
        'fileName': _backupMarkdownName,
        'mimeType': 'text/markdown',
        'content': mdContent,
      });
      return (jsonOk ?? false) && (mdOk ?? false);
    } catch (_) {
      return false;
    }
  }

  Future<void> shareText(String text, {String? subject}) async {
    try {
      await _mediaChannel.invokeMethod<void>('shareText', {
        'text': text,
        'subject': subject,
      });
    } catch (_) {}
  }
}
