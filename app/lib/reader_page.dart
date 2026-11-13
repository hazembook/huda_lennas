import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'l10n/app_localizations.dart';
import 'palette.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key, required this.episode, required this.audioPath});

  final EpisodeInfo episode;
  final String audioPath;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final AudioPlayer _player = AudioPlayer();
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener =
      ItemPositionsListener.create();
  final ValueNotifier<int> _currentWord = ValueNotifier<int>(-1);
  final ValueNotifier<Duration> _position = ValueNotifier<Duration>(
    Duration.zero,
  );

  EpisodeData? _data;
  String? _error;
  bool _loading = true;
  bool _follow = true;
  bool _seeking = false;
  double _speed = 1.0;
  int _lastParagraph = -1;
  Duration? _duration;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration?>? _durationSub;

  SharedPreferences? _prefs;
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);
  AppLocalizations? _strings;
  bool _started = false;
  bool _askedNotifications = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _strings = AppLocalizations.of(context);
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _stateSub?.cancel();
    _durationSub?.cancel();
    _savePosition(_player.position, force: true);
    unawaited(_player.dispose());
    _currentWord.dispose();
    _position.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final source = await rootBundle.loadString(widget.episode.jsonAsset);
      final data = EpisodeData.parse(source);
      _prefs = await SharedPreferences.getInstance();

      await _player.setAudioSource(
        AudioSource.file(
          widget.audioPath,
          tag: MediaItem(
            id: widget.episode.id,
            album: _strings!.appName,
            title: widget.episode.title,
            artist: _strings!.artistName,
          ),
        ),
      );
      await _player.setSpeed(_speed);
      _duration = _player.duration;

      final saved = _prefs?.getInt('pos:${widget.episode.id}') ?? 0;
      final limit = _duration?.inMilliseconds;
      if (saved > 2000 && (limit == null || saved < limit - 2000)) {
        await _player.seek(Duration(milliseconds: saved));
      }

      _positionSub = _player.positionStream.listen(_onPosition);
      _stateSub = _player.playerStateStream.listen((_) {
        if (mounted) setState(() {});
      });
      _durationSub = _player.durationStream.listen((value) {
        if (mounted && value != null) {
          setState(() => _duration = value);
        }
      });

      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _currentWord.value = data.wordIndexAt(_seconds(_player.position));
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _error = exception.toString();
        _loading = false;
      });
    }
  }

  double _seconds(Duration duration) => duration.inMilliseconds / 1000;

  void _onPosition(Duration position) {
    if (_seeking) return;
    _position.value = position;
    final data = _data;
    if (data == null) return;

    final index = data.wordIndexAt(_seconds(position));
    if (index == _currentWord.value) {
      return;
    }
    _currentWord.value = index;

    if (index >= 0) {
      _maybeFollow(data, index);
    }
    _savePosition(position);
  }

  void _maybeFollow(EpisodeData data, int index) {
    if (!_follow || !_player.playing) return;
    final paragraph = data.paragraphIndexForWord(index);
    final visible = _positionsListener.itemPositions.value.any(
      (position) =>
          position.index == paragraph &&
          position.itemLeadingEdge < 1 &&
          position.itemTrailingEdge > 0,
    );
    if (paragraph == _lastParagraph && visible) return;
    _lastParagraph = paragraph;
    _scrollToParagraph(paragraph);
  }

  void _scrollToParagraph(int index) {
    if (!_scrollController.isAttached) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.isAttached) {
          _scrollToParagraph(index);
        }
      });
      return;
    }
    _scrollController.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.25,
    );
  }

  void _enableFollow() {
    setState(() => _follow = true);
    _lastParagraph = -1;
    final data = _data;
    final index = _currentWord.value;
    if (data != null && index >= 0) {
      _scrollToParagraph(data.paragraphIndexForWord(index));
    }
  }

  void _savePosition(Duration position, {bool force = false}) {
    final prefs = _prefs;
    if (prefs == null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSave) < const Duration(seconds: 5)) {
      return;
    }
    _lastSave = now;
    unawaited(
      prefs.setInt('pos:${widget.episode.id}', position.inMilliseconds),
    );
  }

  Future<void> _seekTo(double seconds) async {
    final target = Duration(milliseconds: (seconds * 1000).round());
    await _player.seek(target);
    _position.value = target;
    if (!_player.playing) {
      await _player.play();
    }
  }

  Future<void> _togglePlay() async {
    if (_player.playing) {
      await _player.pause();
      return;
    }
    await _ensureNotificationPermission();
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    await _player.play();
  }

  Future<void> _ensureNotificationPermission() async {
    if (_askedNotifications || !Platform.isAndroid) return;
    _askedNotifications = true;
    final status = await Permission.notification.status;
    if (status.isGranted || status.isLimited) return;
    final result = await Permission.notification.request();
    if (!mounted) return;
    if (result.isDenied || result.isPermanentlyDenied) {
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
  }

  Future<void> _seekRelative(int seconds) async {
    final current = _player.position;
    final target = current + Duration(seconds: seconds);
    final max = _duration ?? _player.duration ?? const Duration(hours: 2);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > max ? max : target);
    await _player.seek(clamped);
    _position.value = clamped;
  }

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              episode.council,
              style: const TextStyle(fontSize: 13, color: muted),
            ),
            Text(
              episode.shortTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _follow ? _l10n.followDisable : _l10n.followEnable,
            onPressed: () {
              if (_follow) {
                setState(() => _follow = false);
              } else {
                _enableFollow();
              }
            },
            icon: Icon(
              _follow ? Icons.my_location : Icons.location_disabled_outlined,
              color: _follow ? accent : muted,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _buildBody(episode),
    );
  }

  Widget _buildBody(EpisodeInfo episode) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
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
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: muted, height: 1.6),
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

    final data = _data!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                episode.topic,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: accentDark,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _l10n.tapWordHint,
                style: const TextStyle(fontSize: 12, color: muted, height: 1.5),
              ),
            ],
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: _currentWord,
            builder: (context, current, _) {
              return NotificationListener<ScrollStartNotification>(
                onNotification: (notification) {
                  if (notification.dragDetails != null && _follow) {
                    setState(() => _follow = false);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(_l10n.followPaused),
                          duration: const Duration(seconds: 4),
                          action: SnackBarAction(
                            label: _l10n.followEnable,
                            onPressed: _enableFollow,
                          ),
                        ),
                      );
                  }
                  return false;
                },
                child: ScrollablePositionedList.builder(
                  itemScrollController: _scrollController,
                  itemPositionsListener: _positionsListener,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: data.paragraphs.length,
                  itemBuilder: (context, index) {
                    final paragraph = data.paragraphs[index];
                    return _ParagraphView(
                      words: data.words,
                      paragraph: paragraph,
                      currentWord: current,
                      onWordTap: _seekTo,
                    );
                  },
                ),
              );
            },
          ),
        ),
        _PlayerBar(
          player: _player,
          position: _position,
          duration: _duration ?? Duration(seconds: data.contentEnd.round()),
          speed: _speed,
          onTogglePlay: _togglePlay,
          onSeekRelative: _seekRelative,
          onSpeedChanged: (value) async {
            await _player.setSpeed(value);
            setState(() => _speed = value);
          },
          onSeekStart: () => _seeking = true,
          onSeekEnd: (value) async {
            final target = Duration(milliseconds: (value * 1000).round());
            await _player.seek(target);
            _position.value = target;
            _seeking = false;
          },
          onScrub: (value) {
            _position.value = Duration(milliseconds: (value * 1000).round());
          },
        ),
      ],
    );
  }
}

class _ParagraphView extends StatelessWidget {
  const _ParagraphView({
    required this.words,
    required this.paragraph,
    required this.currentWord,
    required this.onWordTap,
  });

  final List<WordTiming> words;
  final ParagraphRange paragraph;
  final int currentWord;
  final ValueChanged<double> onWordTap;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var index = paragraph.start; index < paragraph.end; index++) {
      final word = words[index];
      if (word.text == '*') {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '۝',
              style: TextStyle(fontSize: 20, color: Color(0xFFB08A55)),
            ),
          ),
        );
        continue;
      }

      final active = index == currentWord;
      children.add(
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: word.alignable ? () => onWordTap(word.start) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: active
                ? BoxDecoration(
                    color: highlight,
                    borderRadius: BorderRadius.circular(4),
                  )
                : null,
            child: Text(
              word.text,
              style: TextStyle(
                fontSize: 21,
                height: 1.75,
                color: word.alignable ? ink : const Color(0xFF8A6A3F),
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      );
    }

    final content = Wrap(
      spacing: 3,
      runSpacing: 2,
      textDirection: TextDirection.rtl,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );

    if (paragraph.type == 'li') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 4, left: 6),
              child: Text('•', style: TextStyle(fontSize: 20, color: accent)),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Padding(padding: const EdgeInsets.only(bottom: 14), child: content);
  }
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({
    required this.player,
    required this.position,
    required this.duration,
    required this.speed,
    required this.onTogglePlay,
    required this.onSeekRelative,
    required this.onSpeedChanged,
    required this.onSeekStart,
    required this.onSeekEnd,
    required this.onScrub,
  });

  final AudioPlayer player;
  final ValueNotifier<Duration> position;
  final Duration duration;
  final double speed;
  final Future<void> Function() onTogglePlay;
  final Future<void> Function(int seconds) onSeekRelative;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onSeekStart;
  final ValueChanged<double> onSeekEnd;
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final maxSeconds = duration.inMilliseconds / 1000;

    return Container(
      decoration: const BoxDecoration(
        color: paperSoft,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<Duration>(
                  valueListenable: position,
                  builder: (context, value, _) {
                    final seconds = value.inMilliseconds / 1000;
                    final clamped = seconds.clamp(0.0, maxSeconds);
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            value: clamped,
                            max: maxSeconds <= 0 ? 1 : maxSeconds,
                            onChangeStart: (_) => onSeekStart(),
                            onChanged: onScrub,
                            onChangeEnd: onSeekEnd,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                formatDuration(clamped),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                              Text(
                                formatDuration(maxSeconds),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    PopupMenuButton<double>(
                      tooltip: l10n.speedTooltip,
                      initialValue: speed,
                      onSelected: onSpeedChanged,
                      itemBuilder: (context) => [
                        for (final value in [0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
                          PopupMenuItem(
                            value: value,
                            child: Text('${value.toStringAsFixed(2)}×'),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          '${speed.toStringAsFixed(2)}×',
                          style: const TextStyle(
                            fontSize: 13,
                            color: accentDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.rewind10,
                      onPressed: () => onSeekRelative(-10),
                      icon: const Icon(Icons.replay_10),
                    ),
                    StreamBuilder<PlayerState>(
                      stream: player.playerStateStream,
                      builder: (context, snapshot) {
                        final playing = snapshot.data?.playing ?? false;
                        return IconButton.filled(
                          iconSize: 32,
                          tooltip: playing ? l10n.pause : l10n.play,
                          onPressed: onTogglePlay,
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: l10n.forward10,
                      onPressed: () => onSeekRelative(10),
                      icon: const Icon(Icons.forward_10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
