import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../services/audio_store.dart';
import '../home/widgets/episode_card.dart';
import '../shared/audio_import_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scope = AppScope.of(context);
    final library = scope.library;
    final playback = scope.playback;
    final annotations = scope.annotations;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([library, playback, annotations]),
        builder: (context, _) {
          final internal = library.internalCount;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _SectionTitle(l10n.settingsAudioSection),
              AudioFolderCard(
                folder: library.audioFolder,
                onPick: () => AudioImportUi.pickFolder(context),
                onRescan: library.refreshAudio,
                onClear: library.clearAudioFolder,
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.library_add_outlined,
                        color: accent,
                      ),
                      title: Text(l10n.importAudioTooltip),
                      subtitle: Text(
                        l10n.importAudioSubtitle,
                        style: const TextStyle(fontSize: 12, color: muted),
                      ),
                      onTap: () => AudioImportUi.pickAndImport(context),
                    ),
                    if (internal > 0) ...[
                      const Divider(height: 1, color: line),
                      ListTile(
                        leading: const Icon(
                          Icons.cleaning_services_outlined,
                          color: Colors.red,
                        ),
                        title: Text(l10n.clearInternalAudio),
                        subtitle: Text(
                          l10n.clearInternalAudioSubtitle(internal),
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        onTap: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: Text(l10n.clearInternalAudio),
                              content: Text(l10n.clearInternalAudioConfirm),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: Text(l10n.cancel),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  child: Text(l10n.delete),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await playback.stopAndClear();
                            await library.clearInternalAudio();
                            if (context.mounted) {
                              AudioImportUi.snack(
                                context,
                                l10n.clearedInternalAudio,
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l10n.settingsNotesSection),
              _NotesFolderCard(
                folder: annotations.notesFolder,
                onPick: () async {
                  final count = await annotations.pickNotesFolder();
                  if (context.mounted && count != null) {
                    AudioImportUi.snack(context, l10n.notesFolderSynced(count));
                  }
                },
                onSync: () async {
                  final ok = await annotations.syncNow();
                  if (context.mounted && ok) {
                    AudioImportUi.snack(
                      context,
                      l10n.notesFolderSynced(annotations.all.length),
                    );
                  }
                },
                onClear: annotations.clearNotesFolder,
              ),
              const SizedBox(height: 20),
              _SectionTitle(l10n.settingsReaderSection),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.readerFontSize,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${playback.fontSize.round()}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 14,
                              color: accentDark,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: playback.fontSize,
                        min: 17,
                        max: 28,
                        divisions: 11,
                        onChanged: playback.setFontSize,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.lineHeightLabel,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            playback.lineHeight.toStringAsFixed(2),
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 14,
                              color: accentDark,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: playback.lineHeight,
                        min: 1.45,
                        max: 2.20,
                        divisions: 15,
                        onChanged: playback.setLineHeight,
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.readerFontPreview,
                          style: TextStyle(
                            fontSize: playback.fontSize,
                            height: playback.lineHeight,
                            color: ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Divider(height: 1, color: line),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.defaultSpeedLabel),
                        trailing: DropdownButton<double>(
                          value: playback.defaultSpeed,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final v in [0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
                              DropdownMenuItem(
                                value: v,
                                child: Text(
                                  '${v.toStringAsFixed(2)}×',
                                  textDirection: TextDirection.ltr,
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) playback.setDefaultSpeed(v);
                          },
                        ),
                      ),
                      const Divider(height: 1, color: line),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.pauseOnSelectLabel),
                        subtitle: Text(
                          l10n.pauseOnSelectSub,
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        value: playback.pauseOnSelect,
                        onChanged: playback.setPauseOnSelect,
                      ),
                      const Divider(height: 1, color: line),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.pauseOnNoteLabel),
                        subtitle: Text(
                          l10n.pauseOnNoteSub,
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        value: playback.pauseOnNote,
                        onChanged: playback.setPauseOnNote,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l10n.settingsAboutSection),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.info_outline, color: accent),
                      title: Text(l10n.aboutTitle),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: Text(l10n.aboutTitle),
                          content: Text(
                            l10n.aboutBody,
                            style: const TextStyle(fontSize: 14, height: 1.8),
                          ),
                          actions: [
                            FilledButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              child: Text(l10n.ok),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: line),
                    ListTile(
                      leading: const Icon(
                        Icons.description_outlined,
                        color: accent,
                      ),
                      title: Text(l10n.fontLicenses),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              LicensePage(applicationName: l10n.appName),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NotesFolderCard extends StatelessWidget {
  const _NotesFolderCard({
    required this.folder,
    required this.onPick,
    required this.onSync,
    required this.onClear,
  });

  final SafFolderInfo? folder;
  final VoidCallback onPick;
  final VoidCallback onSync;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = folder;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bookmarks_outlined, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.notesFolderTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: accentDark,
                    ),
                  ),
                ),
                if (selected != null) ...[
                  IconButton(
                    tooltip: l10n.syncNow,
                    visualDensity: VisualDensity.compact,
                    onPressed: onSync,
                    icon: const Icon(Icons.sync, size: 20, color: accent),
                  ),
                  IconButton(
                    tooltip: l10n.clearFolder,
                    visualDensity: VisualDensity.compact,
                    onPressed: onClear,
                    icon: const Icon(Icons.close, size: 20, color: muted),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            if (selected == null)
              Text(
                l10n.notesFolderUnset,
                style: const TextStyle(fontSize: 13, height: 1.6, color: muted),
              )
            else
              Text(
                selected.displayPath,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Color(0xFF5A4832),
                ),
              ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonalIcon(
                onPressed: onPick,
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                label: Text(
                  selected == null ? l10n.chooseFolder : l10n.changeFolder,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: accentDark,
        ),
      ),
    );
  }
}
