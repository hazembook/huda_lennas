import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/catalog.dart';
import '../notes/notes_page.dart';
import '../reader/reader_page.dart';
import '../settings/settings_page.dart';
import '../shared/audio_import_ui.dart';
import '../shared/update_dialog.dart';
import 'widgets/episode_card.dart';

enum _MissingAudioAction { cancel, download, pickFolder, pickFile }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppLocalizations get _l10n => AppLocalizations.of(context);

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

  Future<void> _downloadOne(EpisodeInfo episode) async {
    final library = AppScope.of(context).library;
    try {
      await library.downloadEpisode(episode);
      if (!mounted) return;
      AudioImportUi.snack(context, _l10n.downloadSuccess(episode.council));
    } catch (exception) {
      if (!mounted) return;
      AudioImportUi.snack(context, _l10n.downloadFailed('$exception'));
    }
  }

  Future<void> _downloadSurah(SurahInfo surah) async {
    final library = AppScope.of(context).library;
    try {
      final count = await library.downloadMissing(surah.episodes);
      if (!mounted) return;
      AudioImportUi.snack(context, _l10n.importSuccess(count));
    } catch (exception) {
      if (!mounted) return;
      AudioImportUi.snack(context, _l10n.downloadFailed('$exception'));
    }
  }

  Future<void> _openEpisode(EpisodeInfo episode) async {
    final library = AppScope.of(context).library;
    if (library.isDownloading(episode)) return;

    final path = library.audioPathFor(episode);
    if (path == null) {
      final action = await showDialog<_MissingAudioAction>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_l10n.noAudioTitle(episode.council)),
          content: Text(_l10n.noAudioBody, style: const TextStyle(height: 1.6)),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(_MissingAudioAction.cancel),
              child: Text(_l10n.cancel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(_MissingAudioAction.pickFile),
              child: Text(_l10n.chooseFile),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(_MissingAudioAction.pickFolder),
              child: Text(_l10n.chooseFolder),
            ),
            if (episode.canDownload)
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(_MissingAudioAction.download),
                child: Text(_l10n.downloadAudio),
              ),
          ],
        ),
      );
      if (!mounted) return;
      if (action == _MissingAudioAction.download) {
        await _downloadOne(episode);
      } else if (action == _MissingAudioAction.pickFolder) {
        await AudioImportUi.pickFolder(context);
      } else if (action == _MissingAudioAction.pickFile) {
        await AudioImportUi.pickAndImport(context, only: episode);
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
    final library = AppScope.of(context).library;
    final playback = AppScope.of(context).playback;
    final ready = library.isReady(episode);
    final fromFolder = library.isFolderLinked(episode);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: paperSoft,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fromFolder)
              ListTile(
                leading: const Icon(Icons.folder_open_outlined),
                title: Text(_l10n.sourceFromFolder),
                subtitle: Text(
                  library.audioFolder?.displayPath ?? '',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            if (episode.canDownload && !library.isDownloading(episode))
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: Text(_l10n.downloadAudio),
                onTap: () {
                  Navigator.of(context).pop();
                  _downloadOne(episode);
                },
              ),
            ListTile(
              leading: const Icon(Icons.audio_file_outlined),
              title: Text(
                ready ? _l10n.replaceAudio : _l10n.importEpisodeAudio,
              ),
              onTap: () {
                Navigator.of(context).pop();
                AudioImportUi.pickAndImport(this.context, only: episode);
              },
            ),
            if (ready && !fromFolder)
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
                    await library.deleteAudio(episode);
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
    final library = AppScope.of(context).library;
    final updates = AppScope.of(context).updates;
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
            tooltip: l10n.notesTitle,
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const NotesPage())),
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          IconButton(
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([library, updates]),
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

          final readyCount = library.episodes.where(library.isReady).length;
          final totalCount = library.episodes.length;

          return RefreshIndicator(
            onRefresh: library.refreshAudio,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (updates.hasPendingUpdate) ...[
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => showUpdateDialog(context, updates),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.system_update_alt, color: accent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.updateBannerTitle(
                                      updates.manifest!.versionName,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.updateBannerBody,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              onPressed: () =>
                                  showUpdateDialog(context, updates),
                              child: Text(l10n.updateAction),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (readyCount < totalCount) ...[
                  IntroCard(ready: readyCount, total: totalCount),
                  if (library.audioFolder == null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.tonalIcon(
                        onPressed: () => AudioImportUi.pickFolder(context),
                        icon: const Icon(
                          Icons.create_new_folder_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.chooseFolder),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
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
                        const Spacer(),
                        if (surah.episodes.any(
                          (ep) => !library.isReady(ep) && ep.canDownload,
                        ))
                          TextButton.icon(
                            onPressed: library.anyDownloading
                                ? null
                                : () => _downloadSurah(surah),
                            icon: const Icon(
                              Icons.cloud_download_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.downloadAll),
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
                        downloading: library.isDownloading(episode),
                        downloadProgress: library.downloadProgressFor(episode),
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
