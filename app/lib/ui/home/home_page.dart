import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/catalog.dart';
import '../../services/audio_store.dart';
import '../../state/library_controller.dart';
import '../reader/reader_page.dart';
import 'widgets/episode_card.dart';

enum _ConflictAction { cancel, switchEpisode, importAnyway }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _importing = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);
  LibraryController get _library => AppScope.of(context).library;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLastCrash());
  }

  Future<void> _checkLastCrash() async {
    try {
      final text = await const MethodChannel('com.huda.reader/media')
          .invokeMethod<String>('getLastCrash');
      if (!mounted || text == null || text.trim().isEmpty) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('سجل آخر خطأ'),
          content: SingleChildScrollView(
            child: SelectableText(
              text,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                Navigator.of(dialogContext).pop();
              },
              child: const Text('نسخ'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await const MethodChannel('com.huda.reader/media')
                      .invokeMethod<void>('clearLastCrash');
                } catch (_) {}
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('مسح'),
            ),
          ],
        ),
      );
    } catch (_) {}
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showAbout() async {
    final l10n = _l10n;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.aboutTitle),
        content: Text(
          l10n.aboutBody,
          style: const TextStyle(fontSize: 14, height: 1.8),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LicensePage(applicationName: l10n.appName),
                ),
              );
            },
            child: Text(l10n.fontLicenses),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAudio({EpisodeInfo? only}) async {
    if (_importing) return;

    List<PlatformFile> files;
    if (only != null) {
      final file = await FilePicker.pickFile(type: FileType.audio);
      if (file == null) return;
      files = [file];
    } else {
      files = await FilePicker.pickFiles(type: FileType.audio);
      if (files.isEmpty) return;
    }

    final readable = files.where((file) => file.path != null).toList();
    if (readable.isEmpty) {
      _snack(_l10n.readFilesFailed);
      return;
    }
    files = readable;

    if (only != null) {
      final file = files.first;
      final check = await _library.validateSource(file.path!, file.name, only);
      if (!mounted) return;

      var target = only;
      var allowMismatch = false;
      if (check.hasConflict) {
        final action = await _confirmSingleConflict(file, only, check);
        if (!mounted || action == _ConflictAction.cancel) return;
        if (action == _ConflictAction.switchEpisode &&
            check.suggested != null) {
          target = check.suggested!;
        } else if (action == _ConflictAction.importAnyway) {
          allowMismatch = true;
        }
      }

      await _import(
        [file],
        {file.name: target},
        allowDurationMismatch: allowMismatch,
      );
      return;
    }

    final assignments = <String, EpisodeInfo?>{};
    final unmatched = <PlatformFile>[];
    for (final file in files) {
      final episode = matchEpisodeByFilename(file.name, _library.episodes);
      assignments[file.name] = episode;
      if (episode == null) unmatched.add(file);
    }

    if (unmatched.isNotEmpty) {
      final chosen = await _showAssignmentDialog(files, assignments);
      if (chosen == null) return;
      assignments.addAll(chosen);
    }

    await _import(files, assignments);
  }

  String? _assignmentWarning(String name, EpisodeInfo? selected) {
    final suggested = matchEpisodeByFilename(name, _library.episodes);
    if (suggested == null || selected == null || suggested.id == selected.id) {
      return null;
    }
    return _l10n.assignMismatch(suggested.council);
  }

  Future<_ConflictAction> _confirmSingleConflict(
    PlatformFile file,
    EpisodeInfo chosen,
    AudioCheck check,
  ) async {
    final l10n = _l10n;
    final parts = <String>[];

    if (check.suggestedByName != null) {
      parts.add(
        l10n.durationMismatchNameConflict(
          file.name,
          check.suggestedByName!.council,
        ),
      );
    }
    if (!check.durationMatchesTarget && check.durationSeconds != null) {
      parts.add(
        l10n.durationMismatchLength(
          formatDuration(check.durationSeconds!),
          chosen.council,
          formatDuration(chosen.contentEnd),
        ),
      );
      if (check.suggestedByDuration != null) {
        parts.add(
          l10n.durationMismatchMatch(check.suggestedByDuration!.council),
        );
      }
    }

    final suggested = check.suggested;
    final result = await showDialog<_ConflictAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          check.durationMatchesTarget
              ? l10n.assignConflictTitle
              : l10n.durationMismatchTitle,
        ),
        content: Text(parts.join('\n\n'), style: const TextStyle(height: 1.7)),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_ConflictAction.importAnyway),
            child: Text(l10n.importAnyway),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_ConflictAction.cancel),
            child: Text(l10n.cancel),
          ),
          if (suggested != null)
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(_ConflictAction.switchEpisode),
              child: Text(l10n.switchToEpisode(suggested.council)),
            ),
        ],
      ),
    );
    return result ?? _ConflictAction.cancel;
  }

  Future<Map<String, EpisodeInfo?>?> _showAssignmentDialog(
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> initial,
  ) {
    final episodes = _library.episodes;
    final byId = {for (final ep in episodes) ep.id: ep};
    final current = Map<String, EpisodeInfo?>.from(initial);

    return showDialog<Map<String, EpisodeInfo?>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_l10n.assignDialogTitle),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _l10n.assignDialogBody,
                    style: const TextStyle(
                      fontSize: 14,
                      color: muted,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final file in files)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DropdownButtonFormField<String>(
                        initialValue: current[file.name]?.id ?? '',
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: file.name,
                          helperText: _assignmentWarning(
                            file.name,
                            current[file.name],
                          ),
                          helperMaxLines: 3,
                          helperStyle: const TextStyle(
                            color: Color(0xFFB3261E),
                            fontSize: 12,
                            height: 1.4,
                          ),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: '',
                            child: Text(_l10n.ignoreFile),
                          ),
                          for (final ep in episodes)
                            DropdownMenuItem(
                              value: ep.id,
                              child: Text(
                                '${ep.number} — ${ep.council}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          setDialogState(() {
                            current[file.name] = value == null || value.isEmpty
                                ? null
                                : byId[value];
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(current),
              child: Text(_l10n.import),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _import(
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> assignments, {
    bool allowDurationMismatch = false,
  }) async {
    if (_importing) return;
    setState(() => _importing = true);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 18),
            Expanded(child: Text(_l10n.importing)),
          ],
        ),
      ),
    );

    ImportOutcome? outcome;
    Object? failure;
    try {
      outcome = await _library.importPickedFiles(
        files,
        assignments: assignments,
        allowDurationMismatch: allowDurationMismatch,
        l10n: _l10n,
      );
    } catch (exception) {
      failure = exception;
    }

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    setState(() => _importing = false);

    if (failure != null) {
      _snack(_l10n.importFailed('$failure'));
      return;
    }

    final result = outcome!;
    if (result.imported == 0) {
      _snack(_l10n.importNone);
    } else {
      _snack(_l10n.importSuccess(result.imported));
    }

    if (result.warnings.isNotEmpty && mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_l10n.importWarningsTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final warning in result.warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '• $warning',
                      style: const TextStyle(height: 1.6),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_l10n.ok),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _openEpisode(EpisodeInfo episode) async {
    final path = _library.audioPathFor(episode);
    if (path == null) {
      final shouldPick = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_l10n.noAudioTitle(episode.council)),
          content: Text(_l10n.noAudioBody, style: const TextStyle(height: 1.6)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(_l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(_l10n.chooseFile),
            ),
          ],
        ),
      );
      if (shouldPick == true) {
        await _pickAudio(only: episode);
      }
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ReaderPage(episode: episode, audioPath: path),
      ),
    );
  }

  Future<void> _showEpisodeMenu(EpisodeInfo episode) async {
    final ready = _library.isReady(episode);
    final playback = AppScope.of(context).playback;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: paperSoft,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.audio_file_outlined),
              title: Text(
                ready ? _l10n.replaceAudio : _l10n.importEpisodeAudio,
              ),
              onTap: () {
                Navigator.of(context).pop();
                _pickAudio(only: episode);
              },
            ),
            if (ready)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: Text(_l10n.deleteAudio),
                onTap: () async {
                  Navigator.of(context).pop();
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(_l10n.deleteAudioTitle),
                      content: Text(_l10n.deleteAudioBody),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(_l10n.cancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(_l10n.delete),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    if (playback.currentEpisode?.id == episode.id) {
                      await playback.stopAndClear();
                    }
                    await _library.deleteAudio(episode);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final library = _library;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.appName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              l10n.appSubtitle,
              style: const TextStyle(fontSize: 13, color: muted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.importAudioTooltip,
            onPressed: _importing ? null : () => _pickAudio(),
            icon: const Icon(Icons.library_add_outlined),
          ),
          IconButton(
            tooltip: l10n.aboutTooltip,
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: library,
        builder: (context, _) {
          if (library.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (library.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40, color: accent),
                    const SizedBox(height: 12),
                    Text(
                      l10n.loadFailed('${library.error}'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.7),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: library.init,
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
            );
          }

          final catalog = library.catalog;
          if (catalog == null) {
            return Center(child: Text(l10n.noData));
          }

          return RefreshIndicator(
            onRefresh: library.refreshAudio,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                IntroCard(
                  ready: library.episodes.where(library.isReady).length,
                  total: library.episodes.length,
                ),
                const SizedBox(height: 20),
                for (final surah in catalog.surahs) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Text(
                          surah.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: accentDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.episodeCount(surah.episodes.length),
                          style: const TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                  for (final episode in surah.episodes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: EpisodeCard(
                        episode: episode,
                        ready: library.isReady(episode),
                        onTap: () => _openEpisode(episode),
                        onLongPress: () => _showEpisodeMenu(episode),
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    l10n.footerNote,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.8,
                      color: muted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
