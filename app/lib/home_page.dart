import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'library.dart';
import 'l10n/app_localizations.dart';
import 'models.dart';
import 'palette.dart';
import 'reader_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final LibraryController _controller = LibraryController();
  bool _importing = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
      if (!await _confirmAssignment(file, only)) return;
      if (!mounted) return;
      await _import([file], {file.name: only});
      return;
    }

    final assignments = <String, EpisodeInfo?>{};
    final unmatched = <PlatformFile>[];
    for (final file in files) {
      final episode = matchEpisodeByFilename(file.name, _controller.episodes);
      assignments[file.name] = episode;
      if (episode == null) {
        unmatched.add(file);
      }
    }

    if (unmatched.isNotEmpty) {
      final chosen = await _showAssignmentDialog(files, assignments);
      if (chosen == null) return;
      assignments.addAll(chosen);
    }

    await _import(files, assignments);
  }

  String? _assignmentWarning(String name, EpisodeInfo? selected) {
    final suggested = matchEpisodeByFilename(name, _controller.episodes);
    if (suggested == null || selected == null || suggested.id == selected.id) {
      return null;
    }
    return _l10n.assignMismatch(suggested.council);
  }

  Future<bool> _confirmAssignment(PlatformFile file, EpisodeInfo chosen) async {
    if (!mounted) return false;
    final suggested = matchEpisodeByFilename(file.name, _controller.episodes);
    if (suggested == null || suggested.id == chosen.id) return true;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.assignConflictTitle),
        content: Text(
          _l10n.assignConflictBody(
            file.name,
            suggested.council,
            chosen.council,
          ),
          style: const TextStyle(height: 1.7),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_l10n.import),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  Future<Map<String, EpisodeInfo?>?> _showAssignmentDialog(
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> initial,
  ) {
    final episodes = _controller.episodes;
    final byId = {for (final episode in episodes) episode.id: episode};
    final current = Map<String, EpisodeInfo?>.from(initial);

    return showDialog<Map<String, EpisodeInfo?>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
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
                              for (final episode in episodes)
                                DropdownMenuItem(
                                  value: episode.id,
                                  child: Text(
                                    '${episode.number} — ${episode.council}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              setDialogState(() {
                                current[file.name] =
                                    value == null || value.isEmpty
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
            );
          },
        );
      },
    );
  }

  Future<void> _import(
    List<PlatformFile> files,
    Map<String, EpisodeInfo?> assignments,
  ) async {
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
      outcome = await _controller.importPickedFiles(
        files,
        assignments: assignments,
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
    final path = _controller.audioPathFor(episode);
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
    final ready = _controller.isReady(episode);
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
                    await _controller.deleteAudio(episode);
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
    final l10n = AppLocalizations.of(context);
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
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40, color: accent),
                    const SizedBox(height: 12),
                    Text(
                      l10n.loadFailed('${_controller.error}'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.7),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _controller.init,
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
            );
          }

          final catalog = _controller.catalog;
          if (catalog == null) {
            return Center(child: Text(l10n.noData));
          }

          return RefreshIndicator(
            onRefresh: _controller.refreshAudio,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _IntroCard(
                  ready: _controller.episodes.where(_controller.isReady).length,
                  total: _controller.episodes.length,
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
                      child: _EpisodeCard(
                        episode: episode,
                        ready: _controller.isReady(episode),
                        onTap: () => _openEpisode(episode),
                        onLongPress: () => _showEpisodeMenu(episode),
                      ),
                    ),
                  const SizedBox(height: 12),
                ],
                const _FooterNote(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.ready, required this.total});

  final int ready;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1E7D5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3D2B6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.headphones_outlined, color: accent, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.introTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: accentDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.introBody(ready, total),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.7,
                    color: Color(0xFF6B563D),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({
    required this.episode,
    required this.ready,
    required this.onTap,
    required this.onLongPress,
  });

  final EpisodeInfo episode;
  final bool ready;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ready
                      ? const Color(0xFFE8F1E4)
                      : const Color(0xFFF1E7D5),
                  shape: BoxShape.circle,
                ),
                child: ready
                    ? const Icon(
                        Icons.check,
                        size: 20,
                        color: Color(0xFF4F7A42),
                      )
                    : Text(
                        episode.number,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: accentDark,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      episode.council,
                      style: const TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      episode.shortTitle,
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.5,
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Meta(
                          icon: Icons.schedule,
                          text: formatDuration(episode.contentEnd),
                        ),
                        _Meta(
                          icon: Icons.text_fields,
                          text: l10n.wordsCount(episode.alignable),
                        ),
                        _StatusChip(ready: ready),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                ready
                    ? Icons.play_circle_fill
                    : Icons.download_for_offline_outlined,
                size: 30,
                color: ready ? accent : const Color(0xFFB49B78),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF8A7458)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: Color(0xFF8A7458)),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.ready});

  final bool ready;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFFE8F1E4) : const Color(0xFFF3EAE0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        ready ? l10n.statusReady : l10n.statusNeedsAudio,
        style: TextStyle(
          fontSize: 11,
          color: ready ? const Color(0xFF4F7A42) : const Color(0xFF8A5A2B),
        ),
      ),
    );
  }
}

class _FooterNote extends StatelessWidget {
  const _FooterNote();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        AppLocalizations.of(context).footerNote,
        style: const TextStyle(fontSize: 12, height: 1.8, color: muted),
        textAlign: TextAlign.center,
      ),
    );
  }
}
