import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/catalog.dart';

const audioExtensions = {
  '.m4a',
  '.mp3',
  '.aac',
  '.ogg',
  '.opus',
  '.webm',
  '.wav',
  '.flac',
};

const allowedAudioExtensionNames = [
  'm4a',
  'mp3',
  'aac',
  'ogg',
  'opus',
  'webm',
  'wav',
  'flac',
];

const _arabicOrdinals = <String, int>{
  'الأول': 1,
  'الثاني': 2,
  'الثالث': 3,
  'الرابع': 4,
  'الخامس': 5,
  'السادس': 6,
  'السابع': 7,
  'الثامن': 8,
  'التاسع': 9,
  'العاشر': 10,
  'الحادي عشر': 11,
  'الثاني عشر': 12,
};

const _mediaChannel = MethodChannel('com.huda.reader/media');

class SafFolderInfo {
  const SafFolderInfo({required this.uri, required this.displayPath});

  final String uri;
  final String displayPath;
}

class SafFolderDraft {
  const SafFolderDraft({
    required this.uri,
    required this.displayPath,
    required this.needsSubdirChoice,
    required this.hasNestedAppDir,
  });

  final String uri;
  final String displayPath;
  final bool needsSubdirChoice;
  final bool hasNestedAppDir;
}

class SafAudioFile {
  const SafAudioFile({
    required this.uri,
    required this.name,
    required this.relativePath,
  });

  final String uri;
  final String name;
  final String relativePath;
}

String _normalizeDigits(String value) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final arabicIndex = arabic.indexOf(char);
    final persianIndex = persian.indexOf(char);
    if (arabicIndex >= 0) {
      buffer.write(arabicIndex);
    } else if (persianIndex >= 0) {
      buffer.write(persianIndex);
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

EpisodeInfo? matchEpisodeByFilename(
  String filename,
  List<EpisodeInfo> episodes,
) {
  final normalizedPath = _normalizeDigits(
    filename.replaceAll('\\', '/').replaceFirst(RegExp(r'\.[^.]+$'), ''),
  );
  final base = p.basename(filename);
  final stem = _normalizeDigits(base.replaceFirst(RegExp(r'\.[^.]+$'), ''));

  for (final episode in episodes) {
    final hint = _normalizeDigits(
      episode.audioHint.replaceFirst(RegExp(r'\.[^.]+$'), ''),
    );
    final dashedId = episode.id.replaceAll('/', '-');
    if (normalizedPath == hint ||
        normalizedPath.endsWith('/$hint') ||
        stem == hint ||
        stem == dashedId) {
      return episode;
    }
    if (normalizedPath.contains(hint) ||
        stem.contains(hint) ||
        stem.contains(dashedId)) {
      return episode;
    }
  }

  final ordinals = _arabicOrdinals.entries.toList()
    ..sort((a, b) => b.key.length.compareTo(a.key.length));
  for (final entry in ordinals) {
    if (stem.contains(entry.key)) {
      final index = entry.value - 1;
      if (index >= 0 && index < episodes.length) {
        return episodes[index];
      }
    }
  }

  final groups = RegExp(r'\d+')
      .allMatches(stem)
      .map((match) => int.tryParse(match.group(0)!))
      .whereType<int>()
      .toSet();

  final numeric = episodes.where((episode) {
    final number = int.tryParse(episode.number);
    return number != null && groups.contains(number);
  }).toList();
  if (numeric.length == 1) {
    return numeric.first;
  }
  if (numeric.length > 1) {
    final bySurah = numeric.where((episode) {
      return normalizedPath.contains(episode.surahId) ||
          stem.contains('الحديد');
    }).toList();
    if (bySurah.length == 1) {
      return bySurah.first;
    }
    return null;
  }

  if (episodes.length == 1) {
    return episodes.first;
  }
  return null;
}

int durationToleranceSeconds(EpisodeInfo episode) =>
    (episode.contentEnd * 0.05).round().clamp(90, 600);

bool durationFitsEpisode(double seconds, EpisodeInfo episode) {
  if (seconds < episode.contentEnd - 5) return false;
  return (seconds - episode.contentEnd) <= durationToleranceSeconds(episode);
}

EpisodeInfo? findEpisodeByDuration(
  double seconds,
  List<EpisodeInfo> episodes, {
  String? excludeId,
}) {
  final matches = episodes
      .where((ep) => ep.id != excludeId && durationFitsEpisode(seconds, ep))
      .toList();
  return matches.length == 1 ? matches.first : null;
}

class AudioCheck {
  const AudioCheck({
    this.durationSeconds,
    this.suggestedByName,
    this.suggestedByDuration,
    required this.durationMatchesTarget,
  });

  final double? durationSeconds;
  final EpisodeInfo? suggestedByName;
  final EpisodeInfo? suggestedByDuration;
  final bool durationMatchesTarget;

  EpisodeInfo? get suggested => suggestedByName ?? suggestedByDuration;

  bool get hasConflict => suggestedByName != null || !durationMatchesTarget;
}

Future<Duration?> probeAudioDuration(String path) async {
  try {
    final ms = await _mediaChannel.invokeMethod<int>('getDurationMs', {
      'path': path,
    });
    return ms == null ? null : Duration(milliseconds: ms);
  } catch (_) {
    return null;
  }
}

class AudioStore {
  AudioStore();

  Directory? _cachedBase;

  Future<Directory> _base() async {
    final cached = _cachedBase;
    if (cached != null) return cached;
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'audio'));
    await directory.create(recursive: true);
    _cachedBase = directory;
    return directory;
  }

  Future<Directory> episodeDir(EpisodeInfo episode) async {
    final base = await _base();
    final directory = Directory(p.join(base.path, episode.surahId));
    await directory.create(recursive: true);
    return directory;
  }

  Future<String?> pathFor(EpisodeInfo episode) async {
    final directory = await episodeDir(episode);
    if (!directory.existsSync()) return null;
    final candidates =
        directory
            .listSync()
            .whereType<File>()
            .where((f) => p.basenameWithoutExtension(f.path) == episode.number)
            .where(
              (f) =>
                  audioExtensions.contains(p.extension(f.path).toLowerCase()),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return candidates.isEmpty ? null : candidates.first.path;
  }

  Future<String> save(EpisodeInfo episode, String sourcePath) async {
    final directory = await episodeDir(episode);
    final extension = p.extension(sourcePath).toLowerCase();
    final safeExtension = audioExtensions.contains(extension)
        ? extension
        : '.m4a';
    final destination = p.join(
      directory.path,
      '${episode.number}$safeExtension',
    );

    for (final file in directory.listSync().whereType<File>()) {
      if (p.basenameWithoutExtension(file.path) == episode.number) {
        await file.delete();
      }
    }

    return (await File(sourcePath).copy(destination)).path;
  }

  Future<void> remove(EpisodeInfo episode) async {
    final directory = await episodeDir(episode);
    for (final file in directory.listSync().whereType<File>()) {
      if (p.basenameWithoutExtension(file.path) == episode.number) {
        await file.delete();
      }
    }
  }

  Future<SafFolderInfo?> getAudioFolder() async {
    try {
      final raw = await _mediaChannel.invokeMapMethod<String, String>(
        'getSafFolder',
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

  Future<SafFolderDraft?> pickAudioFolderDraft() async {
    final raw = await _mediaChannel.invokeMapMethod<String, dynamic>(
      'pickSafFolder',
    );
    if (raw == null || raw['uri'] == null) return null;
    return SafFolderDraft(
      uri: raw['uri'] as String,
      displayPath: raw['displayPath'] as String? ?? raw['uri'] as String,
      needsSubdirChoice: raw['needsSubdirChoice'] as bool? ?? false,
      hasNestedAppDir: raw['hasNestedAppDir'] as bool? ?? false,
    );
  }

  Future<SafFolderInfo?> configureAudioFolder({required bool useSubdir}) async {
    final raw = await _mediaChannel.invokeMapMethod<String, String>(
      'configureSafFolder',
      {'useSubdir': useSubdir},
    );
    if (raw == null || raw['uri'] == null) return null;
    return SafFolderInfo(
      uri: raw['uri']!,
      displayPath: raw['displayPath'] ?? raw['uri']!,
    );
  }

  Future<void> clearAudioFolder() async {
    try {
      await _mediaChannel.invokeMethod<void>('clearSafFolder');
    } catch (_) {}
  }

  Future<List<SafAudioFile>> listAudioFolderFiles() async {
    try {
      final raw = await _mediaChannel.invokeListMethod<dynamic>(
        'listAudioFolderFiles',
      );
      if (raw == null) return const [];
      final files = <SafAudioFile>[];
      for (final item in raw) {
        final map = Map<String, dynamic>.from(item as Map);
        final name = map['name'] as String? ?? '';
        final ext = p.extension(name).toLowerCase();
        if (!audioExtensions.contains(ext)) continue;
        files.add(
          SafAudioFile(
            uri: map['uri'] as String,
            name: name,
            relativePath: map['relativePath'] as String? ?? name,
          ),
        );
      }
      return files;
    } catch (_) {
      return const [];
    }
  }
}
