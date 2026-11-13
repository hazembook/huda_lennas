import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'l10n/app_localizations.dart';

const _audioExtensions = {
  '.m4a',
  '.mp3',
  '.aac',
  '.ogg',
  '.opus',
  '.wav',
  '.flac',
};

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
  final base = p.basename(filename);
  final stem = _normalizeDigits(base.replaceFirst(RegExp(r'\.[^.]+$'), ''));

  for (final episode in episodes) {
    final hint = _normalizeDigits(
      episode.audioHint.replaceFirst(RegExp(r'\.[^.]+$'), ''),
    );
    final dashedId = episode.id.replaceAll('/', '-');
    if (stem == hint || stem == dashedId) {
      return episode;
    }
    if (stem.contains(hint) || stem.contains(dashedId)) {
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
      return stem.contains(episode.surahId) || stem.contains('الحديد');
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

class AudioStore {
  AudioStore();

  Directory? _cachedBase;

  Future<Directory> _base() async {
    final cached = _cachedBase;
    if (cached != null) {
      return cached;
    }
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'audio'));
    await directory.create(recursive: true);
    _cachedBase = directory;
    return directory;
  }

  Future<Directory> _episodeDir(EpisodeInfo episode) async {
    final base = await _base();
    final directory = Directory(p.join(base.path, episode.surahId));
    await directory.create(recursive: true);
    return directory;
  }

  Future<String?> pathFor(EpisodeInfo episode) async {
    final directory = await _episodeDir(episode);
    if (!directory.existsSync()) {
      return null;
    }
    final candidates =
        directory
            .listSync()
            .whereType<File>()
            .where(
              (file) => p.basenameWithoutExtension(file.path) == episode.number,
            )
            .where(
              (file) => _audioExtensions.contains(
                p.extension(file.path).toLowerCase(),
              ),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return candidates.isEmpty ? null : candidates.first.path;
  }

  Future<String> save(EpisodeInfo episode, String sourcePath) async {
    final directory = await _episodeDir(episode);
    final extension = p.extension(sourcePath).toLowerCase();
    final safeExtension = _audioExtensions.contains(extension)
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
    final directory = await _episodeDir(episode);
    for (final file in directory.listSync().whereType<File>()) {
      if (p.basenameWithoutExtension(file.path) == episode.number) {
        await file.delete();
      }
    }
  }
}

class ImportOutcome {
  const ImportOutcome({
    required this.imported,
    required this.skipped,
    required this.warnings,
  });

  final int imported;
  final int skipped;
  final List<String> warnings;
}

class LibraryController extends ChangeNotifier {
  LibraryController({AudioStore? store}) : _store = store ?? AudioStore();

  final AudioStore _store;
  final Map<String, String> _audioPaths = {};

  Catalog? catalog;
  bool loading = true;
  String? error;

  List<EpisodeInfo> get episodes => catalog?.episodes ?? const [];

  bool isReady(EpisodeInfo episode) => _audioPaths.containsKey(episode.id);

  String? audioPathFor(EpisodeInfo episode) => _audioPaths[episode.id];

  Future<void> init() async {
    loading = true;
    notifyListeners();
    try {
      final source = await rootBundle.loadString('assets/catalog.json');
      catalog = Catalog.parse(source);
      await refreshAudio();
      error = null;
    } catch (exception) {
      error = exception.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshAudio() async {
    final all = episodes;
    for (final episode in all) {
      final path = await _store.pathFor(episode);
      if (path == null) {
        _audioPaths.remove(episode.id);
      } else {
        _audioPaths[episode.id] = path;
      }
    }
    notifyListeners();
  }

  Future<String> importFile(EpisodeInfo episode, String sourcePath) async {
    final saved = await _store.save(episode, sourcePath);
    _audioPaths[episode.id] = saved;
    notifyListeners();
    return saved;
  }

  Future<void> deleteAudio(EpisodeInfo episode) async {
    await _store.remove(episode);
    _audioPaths.remove(episode.id);
    notifyListeners();
  }

  Future<ImportOutcome> importPickedFiles(
    List<PlatformFile> files, {
    Map<String, EpisodeInfo?> assignments = const {},
    required AppLocalizations l10n,
  }) async {
    var imported = 0;
    var skipped = 0;
    final warnings = <String>[];
    final used = <String>{};

    for (final file in files) {
      final sourcePath = file.path;
      if (sourcePath == null) {
        skipped += 1;
        warnings.add(l10n.warningUnreadable(file.name));
        continue;
      }

      final assigned = assignments.containsKey(file.name)
          ? assignments[file.name]
          : matchEpisodeByFilename(file.name, episodes);
      if (assigned == null) {
        skipped += 1;
        warnings.add(l10n.warningNoMatch(file.name));
        continue;
      }
      if (used.contains(assigned.id)) {
        skipped += 1;
        warnings.add(l10n.warningDuplicate(assigned.number, file.name));
        continue;
      }
      used.add(assigned.id);

      try {
        final saved = await importFile(assigned, sourcePath);
        imported += 1;
        final duration = await _probeDuration(saved);
        if (duration != null) {
          final seconds = duration.inMilliseconds / 1000;
          if (seconds < assigned.contentEnd - 5) {
            warnings.add(
              l10n.warningShortAudio(
                assigned.number,
                formatDuration(seconds),
                formatDuration(assigned.contentEnd),
              ),
            );
          } else {
            final tolerance = (assigned.contentEnd * 0.05).round().clamp(
              90,
              600,
            );
            if (seconds - assigned.contentEnd > tolerance) {
              warnings.add(
                l10n.warningLongAudio(
                  assigned.number,
                  formatDuration(seconds),
                  formatDuration(assigned.contentEnd),
                ),
              );
            }
          }
        }
      } catch (exception) {
        skipped += 1;
        warnings.add(l10n.warningImportFailed(file.name, '$exception'));
      }
    }

    await refreshAudio();
    return ImportOutcome(
      imported: imported,
      skipped: skipped,
      warnings: warnings,
    );
  }

  Future<Duration?> _probeDuration(String path) async {
    final player = AudioPlayer();
    try {
      await player.setAudioSource(
        AudioSource.file(
          path,
          tag: MediaItem(id: path, title: 'probe'),
        ),
      );
      return player.duration;
    } catch (_) {
      return null;
    } finally {
      await player.dispose();
    }
  }
}
