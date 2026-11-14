import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([library, playback]),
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
                            height: 1.7,
                            color: ink,
                          ),
                        ),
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
