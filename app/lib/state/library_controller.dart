import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/catalog.dart';
import '../services/audio_downloader.dart';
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
  LibraryController({AudioStore? store, AudioDownloader? downloader})
    : _store = store ?? AudioStore(),
      _downloader = downloader ?? AudioDownloader();

  final AudioStore _store;
  final AudioDownloader _downloader;
  final Map<String, String> _audioPaths = {};
  final Set<String> _folderLinkedIds = {};
  final Map<String, double?> _downloadProgress = {};

  Catalog? catalog;
  SafFolderInfo? audioFolder;
  bool loading = true;
  String? error;
  int _lastFolderMatched = 0;

  List<EpisodeInfo> get episodes => catalog?.episodes ?? const [];

  bool isReady(EpisodeInfo episode) => _audioPaths.containsKey(episode.id);

  bool isFolderLinked(EpisodeInfo episode) =>
      _folderLinkedIds.contains(episode.id);

  bool isDownloading(EpisodeInfo episode) =>
      _downloadProgress.containsKey(episode.id);

  double? downloadProgressFor(EpisodeInfo episode) =>
      _downloadProgress[episode.id];

  bool get anyDownloading => _downloadProgress.isNotEmpty;

  int get internalCount =>
      episodes.where((ep) => isReady(ep) && !isFolderLinked(ep)).length;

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
    audioFolder = await _store.getAudioFolder();
    _audioPaths.clear();
    _folderLinkedIds.clear();

    for (final episode in episodes) {
      final local = await _store.pathFor(episode);
      if (local != null) {
        _audioPaths[episode.id] = local;
      }
    }

    final matchedInFolder = <String>{};
    if (audioFolder != null) {
      final safFiles = await _store.listAudioFolderFiles();
      for (final file in safFiles) {
        final matched = matchEpisodeByFilename(file.relativePath, episodes);
        if (matched == null) continue;
        matchedInFolder.add(matched.id);
        if (!_audioPaths.containsKey(matched.id)) {
          _audioPaths[matched.id] = file.uri;
          _folderLinkedIds.add(matched.id);
        }
      }
    }
    _lastFolderMatched = matchedInFolder.length;

    notifyListeners();
  }

  Future<SafFolderDraft?> pickAudioFolderDraft() =>
      _store.pickAudioFolderDraft();

  Future<int?> configureAudioFolder({required bool useSubdir}) async {
    final configured = await _store.configureAudioFolder(useSubdir: useSubdir);
    if (configured == null) return null;
    audioFolder = configured;
    await refreshAudio();
    return _lastFolderMatched;
  }

  Future<void> clearAudioFolder() async {
    await _store.clearAudioFolder();
    audioFolder = null;
    await refreshAudio();
  }

  Future<void> clearInternalAudio() async {
    for (final episode in episodes) {
      if (isReady(episode) && !isFolderLinked(episode)) {
        await _store.remove(episode);
      }
    }
    await refreshAudio();
  }

  Future<String> importFile(EpisodeInfo episode, String sourcePath) async {
    final saved = await _store.save(episode, sourcePath);
    _audioPaths[episode.id] = saved;
    _folderLinkedIds.remove(episode.id);
    notifyListeners();
    return saved;
  }

  Future<void> deleteAudio(EpisodeInfo episode) async {
    await _store.remove(episode);
    await refreshAudio();
  }

  Future<void> downloadEpisode(EpisodeInfo episode) async {
    if (isDownloading(episode)) return;
    _downloadProgress[episode.id] = null;
    notifyListeners();
    try {
      final dir = await _store.episodeDir(episode);
      final result = await _downloader.download(
        episode,
        dir,
        preferSafFolder: audioFolder != null,
        onProgress: (progress) {
          _downloadProgress[episode.id] = progress;
          notifyListeners();
        },
      );
      _audioPaths[episode.id] = result.path;
      if (result.inSafFolder) {
        _folderLinkedIds.add(episode.id);
      } else {
        _folderLinkedIds.remove(episode.id);
      }
    } finally {
      _downloadProgress.remove(episode.id);
      notifyListeners();
    }
  }

  Future<int> downloadMissing(List<EpisodeInfo> list) async {
    var downloaded = 0;
    for (final episode in list) {
      if (isReady(episode) || !episode.canDownload || isDownloading(episode)) {
        continue;
      }
      await downloadEpisode(episode);
      downloaded += 1;
    }
    return downloaded;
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
        warnings.add(l10n.warningUnreadable('\u2066${file.name}\u2069'));
        continue;
      }

      final assigned = assignments.containsKey(file.name)
          ? assignments[file.name]
          : matchEpisodeByFilename(file.name, episodes);
      if (assigned == null) {
        skipped += 1;
        warnings.add(l10n.warningNoMatch('\u2066${file.name}\u2069'));
        continue;
      }
      if (used.contains(assigned.id)) {
        skipped += 1;
        warnings.add(
          l10n.warningDuplicate(assigned.number, '\u2066${file.name}\u2069'),
        );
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
        warnings.add(
          l10n.warningImportFailed('\u2066${file.name}\u2069', '$exception'),
        );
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
