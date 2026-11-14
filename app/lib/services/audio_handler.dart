import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

Future<HudaAudioHandler> initAudioService(String channelName) {
  return AudioService.init(
    builder: HudaAudioHandler.new,
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.huda.reader.audio',
      androidNotificationChannelName: channelName,
      androidNotificationIcon: 'drawable/ic_notification',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      fastForwardInterval: const Duration(seconds: 10),
      rewindInterval: const Duration(seconds: 10),
    ),
  );
}

class HudaAudioHandler extends BaseAudioHandler with SeekHandler {
  HudaAudioHandler() {
    _player.playbackEventStream.listen(
      (event) => playbackState.add(_transformEvent(event)),
      onError: (Object _, StackTrace _) {},
    );
    _player.playingStream.listen(
      (_) => playbackState.add(_transformEvent(_player.playbackEvent)),
    );
  }

  final AudioPlayer _player = AudioPlayer();

  bool get playing => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  double get speed => _player.speed;
  ProcessingState get processingState => _player.processingState;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  Future<Duration?> loadFile({
    required String path,
    required MediaItem item,
    Duration? initialPosition,
    double speed = 1.0,
  }) async {
    await _player.pause();
    mediaItem.add(item);
    final uri = path.startsWith('content://')
        ? Uri.parse(path)
        : Uri.file(path);
    final loaded = await _player.setAudioSource(
      AudioSource.uri(uri),
      initialPosition: initialPosition,
    );
    await _player.setSpeed(speed);
    if (loaded != null && item.duration != loaded) {
      mediaItem.add(item.copyWith(duration: loaded));
    }
    playbackState.add(_transformEvent(_player.playbackEvent));
    return loaded;
  }

  Future<void> suspend() => _player.pause();

  @override
  Future<void> onTaskRemoved() async {
    await _player.stop();
    await super.stop();
    await super.onTaskRemoved();
  }

  @override
  Future<void> onNotificationDeleted() async {
    await _player.pause();
    await super.stop();
  }

  @override
  Future<void> play() async {
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) async {
    final max = _player.duration;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (max != null && position > max ? max : position);
    await _player.seek(clamped);
  }

  @override
  Future<void> fastForward() =>
      seek(_player.position + const Duration(seconds: 10));

  @override
  Future<void> rewind() => seek(_player.position - const Duration(seconds: 10));

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> stop() async {
    await _player.pause();
    await super.stop();
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    final isPlaying = _player.playing;
    return PlaybackState(
      controls: [
        MediaControl.rewind,
        if (isPlaying) MediaControl.pause else MediaControl.play,
        MediaControl.fastForward,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.playPause,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: isPlaying,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }
}
