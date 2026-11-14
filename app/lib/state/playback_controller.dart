import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/catalog.dart';
import '../models/episode_data.dart';
import '../services/audio_handler.dart';

class PlaybackController extends ChangeNotifier {
  PlaybackController({
    required this.handler,
    required this.appName,
    required this.artistName,
  }) {
    _posSub = handler.positionStream.listen(_onPosition);
    _durSub = handler.durationStream.listen((value) {
      if (value != null && value != duration) {
        duration = value;
        notifyListeners();
      }
    });
    _stateSub = handler.playerStateStream.listen((state) {
      if (state.playing) {
        followTick.value++;
      }
      notifyListeners();
    });
  }

  final HudaAudioHandler handler;
  final String appName;
  final String artistName;

  final ValueNotifier<int> currentWord = ValueNotifier<int>(-1);
  final ValueNotifier<Duration> position = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<int> followTick = ValueNotifier<int>(0);

  EpisodeInfo? currentEpisode;
  EpisodeData? currentData;
  Duration? duration;
  bool loading = false;
  bool hasAudio = false;
  String? error;
  bool follow = true;

  double speed = 1.0;
  double defaultSpeed = 1.0;
  double fontSize = 21.0;
  double lineHeight = 1.75;
  bool pauseOnSelect = false;
  bool pauseOnNote = true;

  bool _seeking = false;
  bool _askedNotifications = false;
  int _loadTicket = 0;
  Future<void> _queue = Future<void>.value();
  SharedPreferences? _prefs;
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  bool get playing => hasAudio && handler.playing;

  Future<void> loadSettings() async {
    _prefs ??= await SharedPreferences.getInstance();
    fontSize = (_prefs?.getDouble('reader_font_size') ?? 21.0).clamp(
      17.0,
      28.0,
    );
    lineHeight = (_prefs?.getDouble('reader_line_height') ?? 1.75).clamp(
      1.45,
      2.2,
    );
    defaultSpeed = (_prefs?.getDouble('reader_default_speed') ?? 1.0).clamp(
      0.75,
      2.0,
    );
    speed = defaultSpeed;
    pauseOnSelect = _prefs?.getBool('reader_pause_on_select') ?? false;
    pauseOnNote = _prefs?.getBool('reader_pause_on_note') ?? true;
    notifyListeners();
  }

  Future<void> setFontSize(double value) async {
    final clamped = value.clamp(17.0, 28.0);
    if (clamped == fontSize) return;
    fontSize = clamped;
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setDouble('reader_font_size', clamped);
  }

  Future<void> setLineHeight(double value) async {
    final clamped = double.parse(value.clamp(1.45, 2.2).toStringAsFixed(2));
    if (clamped == lineHeight) return;
    lineHeight = clamped;
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setDouble('reader_line_height', clamped);
  }

  Future<void> setDefaultSpeed(double value) async {
    final clamped = value.clamp(0.75, 2.0);
    defaultSpeed = clamped;
    speed = clamped;
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setDouble('reader_default_speed', clamped);
  }

  Future<void> setPauseOnSelect(bool value) async {
    if (pauseOnSelect == value) return;
    pauseOnSelect = value;
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setBool('reader_pause_on_select', value);
  }

  Future<void> setPauseOnNote(bool value) async {
    if (pauseOnNote == value) return;
    pauseOnNote = value;
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setBool('reader_pause_on_note', value);
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action(), onError: (_) => action());
    _queue = next.then((_) {}, onError: (_) {});
    return next;
  }

  double _seconds(Duration d) => d.inMilliseconds / 1000.0;

  Future<void> openEpisode(
    EpisodeInfo episode,
    String? audioPath, {
    int? initialWord,
  }) async {
    final ticket = ++_loadTicket;
    loading = true;
    hasAudio = audioPath != null;
    error = null;
    follow = audioPath != null;
    speed = defaultSpeed;
    currentEpisode = episode;
    currentData = null;
    currentWord.value = -1;
    position.value = Duration.zero;
    notifyListeners();

    try {
      final raw = await rootBundle.loadString(episode.jsonAsset);
      final data = EpisodeData.parse(raw);
      await loadSettings();
      if (ticket != _loadTicket) return;

      if (audioPath == null) {
        await _enqueue(() => handler.suspend());
        if (ticket != _loadTicket) return;
        currentData = data;
        currentWord.value = initialWord ?? -1;
        loading = false;
        notifyListeners();
        return;
      }

      final approxMaxMs = (episode.contentEnd * 1000).round();
      final Duration initialPos;
      if (initialWord != null &&
          initialWord >= 0 &&
          initialWord < data.words.length) {
        initialPos = Duration(
          milliseconds: (data.words[initialWord].start * 1000).round(),
        );
      } else {
        final savedMs = _prefs?.getInt('pos:${episode.id}') ?? 0;
        initialPos = (savedMs > 2000 && savedMs < approxMaxMs - 2000)
            ? Duration(milliseconds: savedMs)
            : Duration.zero;
      }

      await _enqueue(() async {
        if (ticket != _loadTicket) return;
        final loaded = await handler.loadFile(
          path: audioPath,
          initialPosition: initialPos,
          speed: speed,
          item: MediaItem(
            id: episode.id,
            album: appName,
            title: episode.title,
            artist: artistName,
            duration: Duration(milliseconds: approxMaxMs),
          ),
        );
        duration = loaded ?? Duration(milliseconds: approxMaxMs);
      });

      if (ticket != _loadTicket) return;
      currentData = data;
      position.value = handler.position;
      currentWord.value = data.wordIndexAt(_seconds(handler.position));
      loading = false;
      notifyListeners();
      followTick.value++;
    } catch (exception) {
      if (ticket != _loadTicket) return;
      loading = false;
      error = exception.toString();
      notifyListeners();
    }
  }

  Future<void> closeReader() async {
    _loadTicket++;
    if (hasAudio) {
      await _savePosition(position.value, force: true);
      await _enqueue(() => handler.suspend());
    }
  }

  Future<void> stopAndClear() async {
    _loadTicket++;
    if (hasAudio) {
      await _savePosition(position.value, force: true);
    }
    hasAudio = false;
    currentEpisode = null;
    currentData = null;
    currentWord.value = -1;
    position.value = Duration.zero;
    await _enqueue(() => handler.stop());
    notifyListeners();
  }

  Future<bool> ensureNotificationPermission() async {
    if (_askedNotifications || !Platform.isAndroid) return true;
    _askedNotifications = true;
    final status = await Permission.notification.status;
    if (status.isGranted || status.isLimited) return true;
    final result = await Permission.notification.request();
    return !(result.isDenied || result.isPermanentlyDenied);
  }

  Future<void> pause() => handler.pause();

  Future<void> play({VoidCallback? onPermissionDenied}) async {
    if (!hasAudio) return;
    final ok = await ensureNotificationPermission();
    if (!ok) onPermissionDenied?.call();
    await handler.play();
    followTick.value++;
  }

  Future<void> togglePlay({VoidCallback? onPermissionDenied}) async {
    if (!hasAudio) return;
    if (handler.playing) {
      await pause();
      return;
    }
    await play(onPermissionDenied: onPermissionDenied);
  }

  Future<void> seekToSeconds(
    double seconds, {
    bool startPlaying = true,
    VoidCallback? onPermissionDenied,
  }) async {
    if (!hasAudio) return;
    final target = Duration(milliseconds: (seconds * 1000).round());
    await handler.seek(target);
    position.value = target;
    final data = currentData;
    if (data != null) {
      currentWord.value = data.wordIndexAt(seconds);
      followTick.value++;
    }
    await _savePosition(target, force: true);
    if (startPlaying && !handler.playing) {
      await play(onPermissionDenied: onPermissionDenied);
    }
  }

  Future<void> seekRelative(int seconds) async {
    if (!hasAudio) return;
    final current = handler.position;
    final target = current + Duration(seconds: seconds);
    final max =
        duration ??
        Duration(seconds: (currentData?.contentEnd ?? 7200).round());
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > max ? max : target);
    await handler.seek(clamped);
    position.value = clamped;
    final data = currentData;
    if (data != null) {
      currentWord.value = data.wordIndexAt(_seconds(clamped));
      followTick.value++;
    }
    await _savePosition(clamped, force: true);
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    await handler.setSpeed(value);
    notifyListeners();
  }

  void setFollow(bool value) {
    if (follow == value) return;
    follow = value;
    notifyListeners();
    if (value) {
      followTick.value++;
    }
  }

  void beginScrub() {
    _seeking = true;
  }

  void updateScrub(double seconds) {
    position.value = Duration(milliseconds: (seconds * 1000).round());
  }

  Future<void> endScrub(double seconds) async {
    if (!hasAudio) return;
    final target = Duration(milliseconds: (seconds * 1000).round());
    await handler.seek(target);
    position.value = target;
    _seeking = false;
    final data = currentData;
    if (data != null) {
      currentWord.value = data.wordIndexAt(seconds);
      followTick.value++;
    }
    await _savePosition(target, force: true);
  }

  void _onPosition(Duration pos) {
    if (_seeking || !hasAudio) return;
    position.value = pos;
    final data = currentData;
    if (data == null) return;

    final index = data.wordIndexAt(_seconds(pos));
    if (index != currentWord.value) {
      currentWord.value = index;
      unawaited(_savePosition(pos));
    }
  }

  Future<void> _savePosition(Duration pos, {bool force = false}) async {
    final ep = currentEpisode;
    final prefs = _prefs;
    if (!hasAudio || ep == null || prefs == null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSave) < const Duration(seconds: 5)) {
      return;
    }
    _lastSave = now;
    await prefs.setInt('pos:${ep.id}', pos.inMilliseconds);
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    currentWord.dispose();
    position.dispose();
    followTick.dispose();
    super.dispose();
  }
}
