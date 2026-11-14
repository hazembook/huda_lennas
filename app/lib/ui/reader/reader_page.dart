import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/app_scope.dart';
import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../models/catalog.dart';
import '../../models/episode_data.dart';
import '../../state/playback_controller.dart';
import 'widgets/paragraph_view.dart';
import 'widgets/player_bar.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key, required this.episode, required this.audioPath});

  final EpisodeInfo episode;
  final String audioPath;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener =
      ItemPositionsListener.create();
  final GlobalKey _listKey = GlobalKey();

  late PlaybackController _playback;
  bool _started = false;
  bool _opening = true;
  EpisodeData? _layoutForData;
  List<List<WordSpanRange>> _paraRanges = const [];
  List<GlobalKey> _paraKeys = const [];
  DateTime _lastAutoScroll = DateTime.fromMillisecondsSinceEpoch(0);

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playback = AppScope.of(context).playback;
    if (!_started) {
      _started = true;
      _playback.currentWord.addListener(_onWordChanged);
      _playback.followTick.addListener(_onFollowTick);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _playback.openEpisode(widget.episode, widget.audioPath);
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

    final initialWord = _playback.currentWord.value;
    if (initialWord >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.isAttached) return;
        final pIdx = data.paragraphIndexForWord(initialWord);
        _scrollController.jumpTo(index: pIdx, alignment: 0.22);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _playback.follow) {
            _ensureWordVisible(data, initialWord, animate: false);
          }
        });
      });
    }
  }

  void _onWordChanged() {
    final data = _playback.currentData;
    final index = _playback.currentWord.value;
    if (data != null && index >= 0 && _playback.follow && _playback.playing) {
      _ensureWordVisible(data, index);
    }
  }

  void _onFollowTick() {
    final data = _playback.currentData;
    final index = _playback.currentWord.value;
    if (data != null && index >= 0 && _playback.follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _playback.follow) {
          _ensureWordVisible(data, index);
        }
      });
    }
  }

  void _ensureWordVisible(
    EpisodeData data,
    int wordIndex, {
    bool animate = true,
  }) {
    if (!_playback.follow || wordIndex < 0) return;
    _ensureLayout(data);

    final pIdx = data.paragraphIndexForWord(wordIndex);
    if (pIdx < 0 || pIdx >= _paraKeys.length) return;

    final now = DateTime.now();
    if (animate &&
        now.difference(_lastAutoScroll) < const Duration(milliseconds: 420)) {
      return;
    }

    final ctx = _paraKeys[pIdx].currentContext;
    final listBox = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (ctx == null || listBox == null) {
      _lastAutoScroll = now;
      _scrollToParagraph(pIdx, alignment: 0.22, animate: animate);
      Future<void>.delayed(Duration(milliseconds: animate ? 380 : 16), () {
        if (mounted &&
            _playback.follow &&
            _playback.currentWord.value == wordIndex) {
          _ensureWordVisible(data, wordIndex, animate: animate);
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

    if (wordTopInList < listHeight * 0.12 ||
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
      ),
      body: ListenableBuilder(
        listenable: _playback,
        builder: (context, _) {
          if (_opening || _playback.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_playback.loading) {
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

          return Column(
            children: [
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
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (notification) {
                    if (notification.direction != ScrollDirection.idle &&
                        _playback.follow) {
                      _playback.setFollow(false);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(_l10n.followPaused),
                            duration: const Duration(seconds: 4),
                            action: SnackBarAction(
                              label: _l10n.followEnable,
                              onPressed: () {
                                _lastAutoScroll =
                                    DateTime.fromMillisecondsSinceEpoch(0);
                                _playback.setFollow(true);
                              },
                            ),
                          ),
                        );
                    }
                    return false;
                  },
                  child: ScrollablePositionedList.builder(
                    key: _listKey,
                    itemScrollController: _scrollController,
                    itemPositionsListener: _positionsListener,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: data.paragraphs.length,
                    itemBuilder: (context, index) {
                      return ParagraphView(
                        words: data.words,
                        paragraph: data.paragraphs[index],
                        ranges: _paraRanges[index],
                        textKey: _paraKeys[index],
                        currentWordListenable: _playback.currentWord,
                        onWordTap: (seconds) => _playback.seekToSeconds(
                          seconds,
                          onPermissionDenied: _showNotificationDeniedSnack,
                        ),
                      );
                    },
                  ),
                ),
              ),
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
