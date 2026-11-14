import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/annotation.dart';
import '../../models/catalog.dart';
import '../../models/episode_data.dart';
import '../../state/annotation_controller.dart';
import '../../state/playback_controller.dart';
import 'widgets/paragraph_view.dart';
import 'widgets/player_bar.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.episode,
    this.audioPath,
    this.initialWord,
  });

  final EpisodeInfo episode;
  final String? audioPath;
  final int? initialWord;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener =
      ItemPositionsListener.create();
  final GlobalKey _listKey = GlobalKey();

  late PlaybackController _playback;
  late AnnotationController _annotations;
  bool _started = false;
  bool _opening = true;
  bool _pausedBySelection = false;
  EpisodeData? _layoutForData;
  List<List<WordSpanRange>> _paraRanges = const [];
  List<GlobalKey> _paraKeys = const [];
  DateTime _lastAutoScroll = DateTime.fromMillisecondsSinceEpoch(0);

  int? _selAnchor;
  int? _selFocus;
  int? _selOrigin;
  TextAnnotation? _editingAnnotation;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  bool get _hasSelection => _selAnchor != null && _selFocus != null;
  int get _selStart => math.min(_selAnchor!, _selFocus!);
  int get _selEnd => math.max(_selAnchor!, _selFocus!);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    _playback = scope.playback;
    _annotations = scope.annotations;
    if (!_started) {
      _started = true;
      _playback.currentWord.addListener(_onWordChanged);
      _playback.followTick.addListener(_onFollowTick);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _playback.openEpisode(
          widget.episode,
          widget.audioPath,
          initialWord: widget.initialWord,
        );
        if (mounted) {
          setState(() => _opening = false);
        }
      });
    }
  }

  @override
  void dispose() {
    _playback.currentWord.removeListener(_onWordChanged);
    _playback.followTick.removeListener(_onFollowTick);
    unawaited(_playback.closeReader());
    super.dispose();
  }

  void _ensureLayout(EpisodeData data) {
    if (identical(_layoutForData, data)) return;
    _layoutForData = data;
    final ranges = <List<WordSpanRange>>[];
    for (final para in data.paragraphs) {
      final list = <WordSpanRange>[];
      var offset = 0;
      for (var i = para.start; i < para.end; i++) {
        final word = data.words[i];
        final display = word.text == '*' ? '۝' : word.text;
        list.add(
          WordSpanRange(
            wordIndex: i,
            start: offset,
            end: offset + display.length,
          ),
        );
        offset += display.length;
        if (i < para.end - 1) offset += 1;
      }
      ranges.add(list);
    }
    _paraRanges = ranges;
    _paraKeys = List<GlobalKey>.generate(
      data.paragraphs.length,
      (_) => GlobalKey(),
    );

    final initialWord = widget.initialWord ?? _playback.currentWord.value;
    if (initialWord >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.isAttached) return;
        final pIdx = data.paragraphIndexForWord(initialWord);
        _scrollController.jumpTo(index: pIdx, alignment: 0.22);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _ensureWordVisible(data, initialWord, animate: false, force: true);
          }
        });
      });
    }
  }

  void _onWordChanged() {
    final data = _playback.currentData;
    final index = _playback.currentWord.value;
    if (data != null &&
        index >= 0 &&
        _playback.follow &&
        _playback.playing &&
        !_hasSelection) {
      _ensureWordVisible(data, index);
    }
  }

  void _onFollowTick() {
    final data = _playback.currentData;
    final index = _playback.currentWord.value;
    if (data != null && index >= 0 && _playback.follow && !_hasSelection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _playback.follow && !_hasSelection) {
          _ensureWordVisible(data, index);
        }
      });
    }
  }

  void _ensureWordVisible(
    EpisodeData data,
    int wordIndex, {
    bool animate = true,
    bool force = false,
  }) {
    if ((_hasSelection && !force) ||
        (!_playback.follow && !force) ||
        wordIndex < 0) {
      return;
    }
    _ensureLayout(data);

    final pIdx = data.paragraphIndexForWord(wordIndex);
    if (pIdx < 0 || pIdx >= _paraKeys.length) return;

    final now = DateTime.now();
    if (animate &&
        !force &&
        now.difference(_lastAutoScroll) < const Duration(milliseconds: 420)) {
      return;
    }

    final ctx = _paraKeys[pIdx].currentContext;
    final listBox = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (ctx == null || listBox == null) {
      _lastAutoScroll = now;
      _scrollToParagraph(pIdx, alignment: 0.22, animate: animate);
      Future<void>.delayed(Duration(milliseconds: animate ? 380 : 16), () {
        if (mounted && (_playback.follow || force) && !_hasSelection) {
          _ensureWordVisible(data, wordIndex, animate: animate, force: force);
        }
      });
      return;
    }

    final render = ctx.findRenderObject();
    if (render is! RenderParagraph) return;

    final para = data.paragraphs[pIdx];
    final localIdx = wordIndex - para.start;
    if (localIdx < 0 || localIdx >= _paraRanges[pIdx].length) return;
    final range = _paraRanges[pIdx][localIdx];

    final boxes = render.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty) return;

    final wordTopInList = render
        .localToGlobal(Offset(0, boxes.first.top), ancestor: listBox)
        .dy;
    final wordBottomInList = render
        .localToGlobal(Offset(0, boxes.last.bottom), ancestor: listBox)
        .dy;
    final listHeight = listBox.size.height;

    if (force ||
        wordTopInList < listHeight * 0.12 ||
        wordBottomInList > listHeight * 0.72) {
      _lastAutoScroll = now;
      final align = (0.25 - (boxes.first.top / listHeight)).clamp(-4.0, 0.35);
      _scrollToParagraph(pIdx, alignment: align, animate: animate);
    }
  }

  void _scrollToParagraph(
    int index, {
    double alignment = 0.25,
    bool animate = true,
  }) {
    if (!_scrollController.isAttached) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.isAttached) {
          _scrollToParagraph(index, alignment: alignment, animate: animate);
        }
      });
      return;
    }
    if (!animate) {
      _scrollController.jumpTo(index: index, alignment: alignment);
      return;
    }
    _scrollController.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: alignment,
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showNotificationDeniedSnack() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_l10n.notificationsDenied),
          action: SnackBarAction(
            label: _l10n.openSettings,
            onPressed: openAppSettings,
          ),
        ),
      );
  }

  void _handleWordTap(EpisodeData data, int wordIndex) {
    if (_hasSelection) {
      setState(() {
        _selFocus = wordIndex;
        final existing = _annotations
            .forEpisode(widget.episode.id)
            .where((a) => a.startWord == _selStart && a.endWord == _selEnd)
            .toList();
        _editingAnnotation = existing.isNotEmpty ? existing.first : null;
      });
      return;
    }
    if (!_playback.hasAudio) return;
    final word = data.words[wordIndex];
    if (word.alignable) {
      _playback.seekToSeconds(
        word.start,
        onPermissionDenied: _showNotificationDeniedSnack,
      );
    }
  }

  void _handleWordLongPress(EpisodeData data, int wordIndex) {
    if (_playback.pauseOnSelect && _playback.playing && !_pausedBySelection) {
      _pausedBySelection = true;
      unawaited(_playback.pause());
    }
    final existing = _annotations
        .forEpisode(widget.episode.id)
        .where((a) => wordIndex >= a.startWord && wordIndex <= a.endWord)
        .toList();

    setState(() {
      _selOrigin = wordIndex;
      if (existing.isNotEmpty) {
        final ann = existing.first;
        _editingAnnotation = ann;
        _selAnchor = ann.startWord;
        _selFocus = ann.endWord;
      } else {
        _editingAnnotation = null;
        _selAnchor = wordIndex;
        _selFocus = wordIndex;
      }
    });
  }

  void _clearSelection({bool resumeIfPaused = true}) {
    setState(() {
      _selAnchor = null;
      _selFocus = null;
      _selOrigin = null;
      _editingAnnotation = null;
    });
    if (resumeIfPaused && _pausedBySelection) {
      _pausedBySelection = false;
      unawaited(
        _playback.play(onPermissionDenied: _showNotificationDeniedSnack),
      );
    }
  }

  void _expandToSentence(EpisodeData data) {
    if (!_hasSelection) return;
    final anchor = _selOrigin ?? _selAnchor!;
    final pIdx = data.paragraphIndexForWord(anchor);
    final para = data.paragraphs[pIdx];
    final endPunct = RegExp(r'[.،؛؟!:۝*]$');

    var start = anchor;
    while (start > para.start) {
      final prev = data.words[start - 1].text;
      if (prev == '*' || endPunct.hasMatch(prev)) break;
      start--;
    }

    var end = anchor;
    while (end < para.end - 1) {
      final cur = data.words[end].text;
      if (cur == '*' || endPunct.hasMatch(cur)) break;
      end++;
    }

    final existing = _annotations
        .forEpisode(widget.episode.id)
        .where((a) => a.startWord == start && a.endWord == end)
        .toList();

    setState(() {
      _selAnchor = start;
      _selFocus = end;
      _editingAnnotation = existing.isNotEmpty ? existing.first : null;
    });
  }

  void _expandToParagraph(EpisodeData data) {
    if (!_hasSelection) return;
    final pIdx = data.paragraphIndexForWord(_selOrigin ?? _selAnchor!);
    final para = data.paragraphs[pIdx];
    final start = para.start;
    final end = para.end - 1;
    final existing = _annotations
        .forEpisode(widget.episode.id)
        .where((a) => a.startWord == start && a.endWord == end)
        .toList();

    setState(() {
      _selAnchor = start;
      _selFocus = end;
      _editingAnnotation = existing.isNotEmpty ? existing.first : null;
    });
  }

  String _excerptFor(EpisodeData data, int start, int end) {
    final tokens = <String>[];
    for (var i = start; i <= end && i < data.words.length; i++) {
      final text = data.words[i].text;
      tokens.add(text == '*' ? '۝' : text);
    }
    return tokens.join(' ');
  }

  double _timestampFor(EpisodeData data, int start, int end) {
    for (var i = start; i <= end && i < data.words.length; i++) {
      if (data.words[i].alignable) return data.words[i].start;
    }
    return data.words[start].start;
  }

  TextAnnotation _buildAnnotation(
    EpisodeData data, {
    required int start,
    required int end,
    required int colorIndex,
    required String note,
    String? id,
  }) {
    return TextAnnotation(
      id: id ?? '${DateTime.now().microsecondsSinceEpoch}',
      episodeId: widget.episode.id,
      episodeTitle: widget.episode.title,
      startWord: start,
      endWord: end,
      paragraphIndex: data.paragraphIndexForWord(start),
      timestampSeconds: _timestampFor(data, start, end),
      excerpt: _excerptFor(data, start, end),
      colorIndex: colorIndex,
      note: note,
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _saveHighlight(EpisodeData data, int colorIndex) async {
    if (!_hasSelection) return;
    final start = _selStart;
    final end = _selEnd;
    final existing = _editingAnnotation;
    await _annotations.upsert(
      _buildAnnotation(
        data,
        id: existing?.id,
        start: start,
        end: end,
        colorIndex: colorIndex,
        note: existing?.note ?? '',
      ),
    );
    _clearSelection();
    _snack(_l10n.highlightSaved);
  }

  Future<void> _openNoteEditor(
    EpisodeData data, {
    TextAnnotation? existing,
  }) async {
    final shouldPause = _playback.pauseOnNote && _playback.playing;
    final resumeAfter = _pausedBySelection || shouldPause;
    _pausedBySelection = false;
    if (shouldPause) {
      await _playback.pause();
    }
    if (!mounted) return;

    final ann = existing ?? _editingAnnotation;
    final start = ann != null && !_hasSelection ? ann.startWord : _selStart;
    final end = ann != null && !_hasSelection ? ann.endWord : _selEnd;
    final excerpt = _excerptFor(data, start, end);
    var colorIndex = ann?.colorIndex ?? 0;
    final controller = TextEditingController(text: ann?.note ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: paperSoft,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ann == null ? _l10n.addNote : _l10n.editNote,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: accentDark,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        noteHighlightColors[colorIndex %
                            noteHighlightColors.length],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    excerpt,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < noteHighlightColors.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: GestureDetector(
                          onTap: () => setSheetState(() => colorIndex = i),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: noteHighlightColors[i],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colorIndex == i ? accentDark : line,
                                width: colorIndex == i ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 5,
                  minLines: 3,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: _l10n.noteHint,
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor: paper,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (ann != null)
                      TextButton.icon(
                        onPressed: () async {
                          await _annotations.remove(ann.id);
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop(false);
                          }
                          _clearSelection(resumeIfPaused: false);
                          _snack(_l10n.noteDeleted);
                        },
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        label: Text(
                          _l10n.delete,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      child: Text(_l10n.cancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      child: Text(_l10n.save),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final noteText = controller.text.trim();
    controller.dispose();

    if (saved == true && mounted) {
      await _annotations.upsert(
        _buildAnnotation(
          data,
          id: ann?.id,
          start: start,
          end: end,
          colorIndex: colorIndex,
          note: noteText,
        ),
      );
      _clearSelection(resumeIfPaused: false);
      _snack(noteText.isEmpty ? _l10n.highlightSaved : _l10n.noteSaved);
    }

    if (resumeAfter && mounted) {
      await _playback.play(onPermissionDenied: _showNotificationDeniedSnack);
    }
  }

  Future<void> _showEpisodeNotesSheet(EpisodeData data) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: paperSoft,
      builder: (sheetContext) => ListenableBuilder(
        listenable: _annotations,
        builder: (sheetContext, _) {
          final items = _annotations.forEpisode(widget.episode.id);
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.55,
            minChildSize: 0.3,
            maxChildSize: 0.85,
            builder: (sheetContext, scrollController) {
              if (items.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _l10n.noNotesYet,
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.8, color: muted),
                    ),
                  ),
                );
              }
              return ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: items.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (sheetContext, index) {
                  if (index == 0) {
                    return Text(
                      _l10n.episodeNotesTitle,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: accentDark,
                      ),
                    );
                  }
                  final item = items[index - 1];
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _ensureWordVisible(data, item.startWord, force: true);
                        if (_playback.hasAudio) {
                          _playback.seekToSeconds(
                            item.timestampSeconds,
                            startPlaying: false,
                          );
                        }
                      },
                      onLongPress: () {
                        Navigator.of(sheetContext).pop();
                        _openNoteEditor(data, existing: item);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color:
                                    noteHighlightColors[item.colorIndex %
                                        noteHighlightColors.length],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.excerpt,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.6,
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
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  formatDuration(item.timestampSeconds),
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: _l10n.share,
                                  icon: const Icon(
                                    Icons.share_outlined,
                                    size: 18,
                                    color: accent,
                                  ),
                                  onPressed: () =>
                                      _annotations.shareAnnotation(item),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: accent,
                                  ),
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _openNoteEditor(data, existing: item);
                                  },
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => _annotations.remove(item.id),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              episode.council,
              style: const TextStyle(fontSize: 13, color: muted),
            ),
            Text(
              episode.shortTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          ListenableBuilder(
            listenable: _annotations,
            builder: (context, _) {
              final data = _playback.currentData;
              final count = _annotations.forEpisode(episode.id).length;
              return IconButton(
                tooltip: _l10n.episodeNotesTitle,
                onPressed: data == null
                    ? null
                    : () => _showEpisodeNotesSheet(data),
                icon: Badge.count(
                  isLabelVisible: count > 0,
                  count: count,
                  backgroundColor: accent,
                  child: const Icon(Icons.bookmarks_outlined),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_playback, _annotations]),
        builder: (context, _) {
          if (_opening || _playback.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_playback.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40, color: accent),
                    const SizedBox(height: 12),
                    Text(
                      _l10n.openFailed,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _playback.error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: muted,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_l10n.back),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = _playback.currentData;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          _ensureLayout(data);

          final epAnnotations = _annotations.forEpisode(episode.id);
          final selStart = _hasSelection ? _selStart : null;
          final selEnd = _hasSelection ? _selEnd : null;

          return Column(
            children: [
              if (_playback.hasAudio)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      _l10n.tapWordHint,
                      style: const TextStyle(
                        fontSize: 12,
                        color: muted,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ScrollablePositionedList.builder(
                  key: _listKey,
                  itemScrollController: _scrollController,
                  itemPositionsListener: _positionsListener,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: data.paragraphs.length,
                  itemBuilder: (context, index) {
                    final para = data.paragraphs[index];
                    final paraAnns = epAnnotations
                        .where(
                          (a) =>
                              a.endWord >= para.start && a.startWord < para.end,
                        )
                        .toList();
                    return ParagraphView(
                      words: data.words,
                      paragraph: para,
                      ranges: _paraRanges[index],
                      textKey: _paraKeys[index],
                      currentWordListenable: _playback.currentWord,
                      fontSize: _playback.fontSize,
                      lineHeight: _playback.lineHeight,
                      annotations: paraAnns,
                      selectionStart: selStart,
                      selectionEnd: selEnd,
                      onWordTap: (wordIndex) => _handleWordTap(data, wordIndex),
                      onWordLongPress: (wordIndex) =>
                          _handleWordLongPress(data, wordIndex),
                    );
                  },
                ),
              ),
              if (_hasSelection)
                _SelectionBar(
                  hasAudio: _playback.hasAudio,
                  editing: _editingAnnotation,
                  onSelectSentence: () => _expandToSentence(data),
                  onSelectParagraph: () => _expandToParagraph(data),
                  onPickColor: (colorIdx) => _saveHighlight(data, colorIdx),
                  onNote: () => _openNoteEditor(data),
                  onShare: () {
                    final item = _buildAnnotation(
                      data,
                      id: _editingAnnotation?.id,
                      start: _selStart,
                      end: _selEnd,
                      colorIndex: _editingAnnotation?.colorIndex ?? 0,
                      note: _editingAnnotation?.note ?? '',
                    );
                    _clearSelection();
                    _annotations.shareAnnotation(item);
                  },
                  onCopy: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: _excerptFor(data, _selStart, _selEnd),
                      ),
                    );
                    _clearSelection();
                    _snack(_l10n.copiedText);
                  },
                  onListen: () {
                    final ts = _timestampFor(data, _selStart, _selEnd);
                    _pausedBySelection = false;
                    _clearSelection(resumeIfPaused: false);
                    _playback.seekToSeconds(
                      ts,
                      onPermissionDenied: _showNotificationDeniedSnack,
                    );
                  },
                  onDelete: _editingAnnotation == null
                      ? null
                      : () async {
                          await _annotations.remove(_editingAnnotation!.id);
                          _clearSelection();
                          _snack(_l10n.noteDeleted);
                        },
                  onClose: _clearSelection,
                )
              else if (_playback.hasAudio)
                PlayerBar(
                  position: _playback.position,
                  duration:
                      _playback.duration ??
                      Duration(seconds: data.contentEnd.round()),
                  playing: _playback.playing,
                  speed: _playback.speed,
                  follow: _playback.follow,
                  onTogglePlay: () => _playback.togglePlay(
                    onPermissionDenied: _showNotificationDeniedSnack,
                  ),
                  onToggleFollow: () {
                    if (_playback.follow) {
                      _playback.setFollow(false);
                    } else {
                      _lastAutoScroll = DateTime.fromMillisecondsSinceEpoch(0);
                      _playback.setFollow(true);
                    }
                  },
                  onSeekRelative: _playback.seekRelative,
                  onSpeedChanged: _playback.setSpeed,
                  onSeekStart: _playback.beginScrub,
                  onScrub: _playback.updateScrub,
                  onSeekEnd: _playback.endScrub,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.hasAudio,
    required this.editing,
    required this.onSelectSentence,
    required this.onSelectParagraph,
    required this.onPickColor,
    required this.onNote,
    required this.onShare,
    required this.onCopy,
    required this.onListen,
    required this.onDelete,
    required this.onClose,
  });

  final bool hasAudio;
  final TextAnnotation? editing;
  final VoidCallback onSelectSentence;
  final VoidCallback onSelectParagraph;
  final ValueChanged<int> onPickColor;
  final VoidCallback onNote;
  final VoidCallback onShare;
  final VoidCallback onCopy;
  final VoidCallback onListen;
  final VoidCallback? onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: paperSoft,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ActionChip(
                    label: Text(l10n.selectSentence),
                    onPressed: onSelectSentence,
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: Text(l10n.selectParagraph),
                    onPressed: onSelectParagraph,
                  ),
                  const Spacer(),
                  for (var i = 0; i < noteHighlightColors.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => onPickColor(i),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: noteHighlightColors[i],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: editing?.colorIndex == i
                                  ? accentDark
                                  : line,
                              width: editing?.colorIndex == i ? 2 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: onNote,
                    icon: const Icon(Icons.edit_note, size: 20),
                    label: Text(
                      editing?.hasNote == true ? l10n.editNote : l10n.addNote,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.share,
                    onPressed: onShare,
                    icon: const Icon(Icons.share_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: l10n.copyText,
                    onPressed: onCopy,
                    icon: const Icon(Icons.copy, size: 19),
                  ),
                  if (hasAudio)
                    IconButton(
                      tooltip: l10n.listenHere,
                      onPressed: onListen,
                      icon: const Icon(Icons.play_arrow, size: 22),
                    ),
                  if (onDelete != null)
                    IconButton(
                      tooltip: l10n.removeHighlight,
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                    ),
                  IconButton(
                    tooltip: l10n.cancel,
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
