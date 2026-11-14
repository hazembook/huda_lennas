import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/annotation.dart';
import '../../models/catalog.dart';
import '../reader/reader_page.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _query = '';
  bool _onlyWithNotes = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openAnnotation(TextAnnotation item) async {
    final library = AppScope.of(context).library;
    EpisodeInfo? ep;
    for (final candidate in library.episodes) {
      if (candidate.id == item.episodeId) {
        ep = candidate;
        break;
      }
    }
    if (ep == null) return;
    final path = library.audioPathFor(ep);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage(
          episode: ep!,
          audioPath: path,
          initialWord: item.startWord,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final annotations = AppScope.of(context).annotations;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notesTitle),
        actions: [
          ListenableBuilder(
            listenable: annotations,
            builder: (context, _) {
              final hasAny = annotations.all.isNotEmpty;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.share,
                    onPressed: !hasAny ? null : annotations.shareAll,
                    icon: const Icon(Icons.share_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.exportMarkdown,
                    onPressed: !hasAny
                        ? null
                        : () {
                            Clipboard.setData(
                              ClipboardData(text: annotations.exportMarkdown()),
                            );
                            _snack(l10n.exportedNotes);
                          },
                    icon: const Icon(Icons.copy_all_outlined),
                  ),
                ],
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: annotations,
        builder: (context, _) {
          final q = _query.trim();
          final items = annotations.all.where((item) {
            if (_onlyWithNotes && !item.hasNote) return false;
            if (q.isEmpty) return true;
            return item.excerpt.contains(q) ||
                item.note.contains(q) ||
                item.episodeTitle.contains(q);
          }).toList();

          if (annotations.all.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.noNotesYet,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.8,
                    color: muted,
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: l10n.searchNotesHint,
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    filled: true,
                    fillColor: paperSoft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: line),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(l10n.filterAll),
                      selected: !_onlyWithNotes,
                      onSelected: (_) => setState(() => _onlyWithNotes = false),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.filterWithNotes),
                      selected: _onlyWithNotes,
                      onSelected: (_) => setState(() => _onlyWithNotes = true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openAnnotation(item),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.episodeTitle.isEmpty
                                          ? item.episodeId
                                          : item.episodeTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: accentDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatDuration(item.timestampSeconds),
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      noteHighlightColors[item.colorIndex %
                                          noteHighlightColors.length],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.excerpt,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.65,
                                    color: ink,
                                  ),
                                ),
                              ),
                              if (item.hasNote) ...[
                                const SizedBox(height: 8),
                                Text(
                                  item.note,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.6,
                                    color: Color(0xFF4A3B2A),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: l10n.share,
                                    onPressed: () =>
                                        annotations.shareAnnotation(item),
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      size: 18,
                                      color: accent,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: l10n.delete,
                                    onPressed: () =>
                                        annotations.remove(item.id),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
