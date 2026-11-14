import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/catalog.dart';
import '../services/audio_store.dart';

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
    for (final episode in episodes) {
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

  Future<AudioCheck> validateSource(
    String sourcePath,
    String fileName,
    EpisodeInfo target,
  ) async {
    final byName = matchEpisodeByFilename(fileName, episodes);
    final suggestedByName = (byName != null && byName.id != target.id)
        ? byName
        : null;

    final duration = await probeAudioDuration(sourcePath);
    if (duration == null) {
      return AudioCheck(
        suggestedByName: suggestedByName,
        durationMatchesTarget: true,
      );
    }

    final seconds = duration.inMilliseconds / 1000.0;
    final fitsTarget = durationFitsEpisode(seconds, target);
    final byDuration = fitsTarget
        ? null
        : findEpisodeByDuration(seconds, episodes, excludeId: target.id);

    return AudioCheck(
      durationSeconds: seconds,
      suggestedByName: suggestedByName,
      suggestedByDuration: byDuration,
      durationMatchesTarget: fitsTarget,
    );
  }

  Future<ImportOutcome> importPickedFiles(
    List<PlatformFile> files, {
    Map<String, EpisodeInfo?> assignments = const {},
    bool allowDurationMismatch = false,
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
        final duration = await probeAudioDuration(sourcePath);
        if (duration != null) {
          final seconds = duration.inMilliseconds / 1000.0;
          if (seconds < assigned.contentEnd - 5) {
            warnings.add(
              l10n.warningShortAudio(
                assigned.number,
                formatDuration(seconds),
                formatDuration(assigned.contentEnd),
              ),
            );
            if (!allowDurationMismatch) {
              skipped += 1;
              continue;
            }
          } else if (seconds - assigned.contentEnd >
              durationToleranceSeconds(assigned)) {
            warnings.add(
              l10n.warningLongAudio(
                assigned.number,
                formatDuration(seconds),
                formatDuration(assigned.contentEnd),
              ),
            );
            if (!allowDurationMismatch) {
              skipped += 1;
              continue;
            }
          }
        }

        await importFile(assigned, sourcePath);
        imported += 1;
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
}
