import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../services/link_service.dart';
import '../../state/update_controller.dart';
import '../home/widgets/episode_card.dart';
import '../shared/audio_import_ui.dart';
import '../shared/update_dialog.dart';
import '../shared/update_error_text.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scope = AppScope.of(context);
    final library = scope.library;
    final playback = scope.playback;
    final annotations = scope.annotations;
    final updates = scope.updates;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([library, playback, annotations, updates]),
        builder: (context, _) {
          final internal = library.internalCount;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
            children: [
              _SectionTitle(l10n.settingsStorageSection),
              AudioFolderCard(
                folder: library.audioFolder,
                onPick: () => AudioImportUi.pickFolder(context),
                onRescan: () async {
                  await library.refreshAudio();
                  final synced = await annotations.syncNow();
                  if (context.mounted && synced) {
                    AudioImportUi.snack(
                      context,
                      l10n.notesFolderSynced(annotations.all.length),
                    );
                  }
                },
                onClear: () async {
                  await library.clearAudioFolder();
                  annotations.clearFolderState();
                },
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
              _SectionTitle(l10n.updateSectionTitle),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.system_update_alt,
                        color: accent,
                      ),
                      title: Text(l10n.updateSectionTitle),
                      subtitle: Text(
                        '${l10n.updateCurrentVersion(updates.currentVersion.isEmpty ? '—' : updates.currentVersion)}\n${_updateStatus(l10n, updates)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: muted,
                          height: 1.6,
                        ),
                      ),
                      trailing: updates.phase == UpdatePhase.checking
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : TextButton(
                              onPressed:
                                  updates.phase == UpdatePhase.downloading
                                  ? null
                                  : () => updates.check(),
                              child: Text(l10n.updateCheck),
                            ),
                    ),
                    if (updates.hasPendingUpdate) ...[
                      const Divider(height: 1, color: line),
                      ListTile(
                        leading: const Icon(
                          Icons.new_releases_outlined,
                          color: accentDark,
                        ),
                        title: Text(l10n.updateAvailableTitle),
                        subtitle: Text(
                          l10n.updateAvailableBody(
                            updates.manifest!.versionName,
                          ),
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        trailing: FilledButton(
                          onPressed: () => showUpdateDialog(context, updates),
                          child: Text(l10n.updateAction),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l10n.settingsAboutSection),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline, color: accent),
                  title: Text(l10n.aboutTitle),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(l10n.aboutTitle),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.aboutBody,
                            style: const TextStyle(fontSize: 14, height: 1.8),
                          ),
                          const SizedBox(height: 14),
                          const Divider(height: 1, color: line),
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              Navigator.of(dialogContext).pop();
                              _openTelegramChannel(context, l10n);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.send_outlined,
                                    color: accent,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.telegramChannelTitle,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          l10n.telegramChannelHandle,
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.open_in_new,
                                    size: 16,
                                    color: muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    LicensePage(applicationName: l10n.appName),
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
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _openTelegramChannel(
  BuildContext context,
  AppLocalizations l10n,
) async {
  try {
    await const LinkService().openTelegramChannel();
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.openLinkFailed)));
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

String _updateStatus(AppLocalizations l10n, UpdateController updates) {
  switch (updates.phase) {
    case UpdatePhase.checking:
      return l10n.updateChecking;
    case UpdatePhase.available:
    case UpdatePhase.ready:
      return l10n.updateAvailableBody(updates.manifest?.versionName ?? '');
    case UpdatePhase.upToDate:
      return l10n.updateUpToDate;
    case UpdatePhase.error:
      return updateErrorText(l10n, updates.errorKind);
    case UpdatePhase.downloading:
      return l10n.updateDownloading;
    case UpdatePhase.idle:
      return l10n.updateIdleHint;
  }
}
