import 'package:flutter/material.dart';

import '../../../core/palette.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/catalog.dart';
import '../../../services/audio_store.dart';

class IntroCard extends StatelessWidget {
  const IntroCard({super.key, required this.ready, required this.total});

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

class AudioFolderCard extends StatelessWidget {
  const AudioFolderCard({
    super.key,
    required this.folder,
    required this.onPick,
    required this.onRescan,
    required this.onClear,
  });

  final SafFolderInfo? folder;
  final VoidCallback onPick;
  final VoidCallback onRescan;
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
                const Icon(Icons.folder_outlined, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.audioFolderTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: accentDark,
                    ),
                  ),
                ),
                if (selected != null) ...[
                  IconButton(
                    tooltip: l10n.rescanFolder,
                    visualDensity: VisualDensity.compact,
                    onPressed: onRescan,
                    icon: const Icon(Icons.refresh, size: 20, color: accent),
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
                l10n.storageFolderUnset,
                style: const TextStyle(fontSize: 13, height: 1.6, color: muted),
              )
            else ...[
              Text(
                selected.displayPath,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Color(0xFF5A4832),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'notes · downloads · local',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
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

class EpisodeCard extends StatelessWidget {
  const EpisodeCard({
    super.key,
    required this.episode,
    required this.ready,
    this.downloading = false,
    this.downloadProgress,
    required this.onTap,
    required this.onLongPress,
  });

  final EpisodeInfo episode;
  final bool ready;
  final bool downloading;
  final double? downloadProgress;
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
                        _StatusChip(ready: ready, downloading: downloading),
                      ],
                    ),
                    if (downloading) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: downloadProgress,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (downloading)
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    value: downloadProgress,
                    strokeWidth: 2.5,
                  ),
                )
              else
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
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 12, color: Color(0xFF8A7458)),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.ready, required this.downloading});

  final bool ready;
  final bool downloading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = downloading
        ? l10n.downloadingStatus
        : (ready ? l10n.statusReady : l10n.statusNeedsAudio);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFFE8F1E4) : const Color(0xFFF3EAE0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: ready ? const Color(0xFF4F7A42) : const Color(0xFF8A5A2B),
        ),
      ),
    );
  }
}
