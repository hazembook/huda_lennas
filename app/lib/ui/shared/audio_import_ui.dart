import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/catalog.dart';
import '../../services/audio_store.dart';
import '../../state/library_controller.dart';

enum _ConflictAction { cancel, switchEpisode, importAnyway }

class AudioImportUi {
  AudioImportUi._();

  static void snack(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  static Future<void> pickFolder(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final scope = AppScope.of(context);
    final draft = await scope.library.pickAudioFolderDraft();
    if (!context.mounted || draft == null) return;

    var useSubdir = draft.hasNestedAppDir;
    if (draft.needsSubdirChoice) {
      final chosen = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.chooseSubdirTitle),
          content: Text(
            l10n.chooseSubdirBody('\u2066${draft.displayPath}\u2069'),
            style: const TextStyle(height: 1.7),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.useFolderDirectly),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.createAppSubdir),
            ),
          ],
        ),
      );
      if (!context.mounted) return;
      if (chosen == null) {
        await scope.library.clearAudioFolder();
        scope.annotations.clearFolderState();
        return;
      }
      useSubdir = chosen;
    }

    final count = await scope.library.configureAudioFolder(
      useSubdir: useSubdir,
    );
    await scope.annotations.syncNow();
    if (!context.mounted || count == null) return;
    snack(context, l10n.folderMatchedCount(count));
  }

  static Future<void> pickAndImport(
    BuildContext context, {
    EpisodeInfo? only,
  }) async {
    final l10n = AppLocalizations.of(context);
    final library = AppScope.of(context).library;

    List<PlatformFile> files;
    if (only != null) {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: allowedAudioExtensionNames,
      );
      if (file == null) return;
      files = [file];
    } else {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedAudioExtensionNames,
      );
      if (files.isEmpty) return;
    }

    if (!context.mounted) return;
    final readable = files.where((file) => file.path != null).toList();
    if (readable.isEmpty) {
      snack(context, l10n.readFilesFailed);
      return;
    }
    files = readable;

    if (only != null) {
      final file = files.first;
      final check = await library.validateSource(file.path!, file.name, only);
      if (!context.mounted) return;

      var target = only;
      var allowMismatch = false;
      if (check.hasConflict) {
        final action = await _confirmSingleConflict(context, file, only, check);
        if (!context.mounted || action == _ConflictAction.cancel) return;
        if (action == _ConflictAction.switchEpisode &&
            check.suggested != null) {
          target = check.suggested!;
        } else if (action == _ConflictAction.importAnyway) {
          allowMismatch = true;
        }
      }

      await _runImport(
        context,
        library,
        [file],
        {file.name: target},
        allowDurationMismatch: allowMismatch,
      );
      return;
    }

    final assignments = <String, EpisodeInfo?>{};
    final unmatched = <PlatformFile>[];
    for (final file in files) {
      final episode = matchEpisodeByFilename(file.name, library.episodes);
      assignments[file.name] = episode;
      if (episode == null) unmatched.add(file);
    }

    if (unmatched.isNotEmpty) {
      final chosen = await _showAssignmentDialog(
        context,
        library,
        files,
        assignments,
      );
      if (!context.mounted || chosen == null) return;
      assignments.addAll(chosen);
    }

    await _runImport(context, library, files, assignments);
  }

  static Future<_ConflictAction> _confirmSingleConflict(
    BuildContext context,
    PlatformFile file,
    EpisodeInfo chosen,
    AudioCheck check,
  ) async {
    final l10n = AppLocalizations.of(context);
    final safeName = '\u2066${file.name}\u2069';
    final parts = <String>[];

    if (check.suggestedByName != null) {
      parts.add(
        l10n.durationMismatchNameConflict(
          safeName,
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

  static Future<Map<String, EpisodeInfo?>?> _showAssignmentDialog(
    BuildContext context,
    LibraryController library,
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> initial,
  ) {
    final l10n = AppLocalizations.of(context);
    final episodes = library.episodes;
    final byId = {for (final ep in episodes) ep.id: ep};
    final current = Map<String, EpisodeInfo?>.from(initial);

    String? assignmentWarning(String name, EpisodeInfo? selected) {
      final suggested = matchEpisodeByFilename(name, episodes);
      if (suggested == null ||
          selected == null ||
          suggested.id == selected.id) {
        return null;
      }
      return l10n.assignMismatch(suggested.council);
    }

    return showDialog<Map<String, EpisodeInfo?>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.assignDialogTitle),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.assignDialogBody,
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
                          helperText: assignmentWarning(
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
                            child: Text(l10n.ignoreFile),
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
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(current),
              child: Text(l10n.import),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _runImport(
    BuildContext context,
    LibraryController library,
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> assignments, {
    bool allowDurationMismatch = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 18),
            Expanded(child: Text(l10n.importing)),
          ],
        ),
      ),
    );

    ImportOutcome? outcome;
    Object? failure;
    try {
      outcome = await library.importPickedFiles(
        files,
        assignments: assignments,
        allowDurationMismatch: allowDurationMismatch,
        l10n: l10n,
      );
    } catch (exception) {
      failure = exception;
    }

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (failure != null) {
      snack(context, l10n.importFailed('$failure'));
      return;
    }

    final result = outcome!;
    if (result.imported == 0) {
      snack(context, l10n.importNone);
    } else {
      snack(context, l10n.importSuccess(result.imported));
    }

    if (result.warnings.isNotEmpty && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.importWarningsTitle),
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
              child: Text(l10n.ok),
            ),
          ],
        ),
      );
    }
  }
}
