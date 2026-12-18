import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';

late AudioHandler audioHandler;

Future<void> playTrackQueue(List<Track> queue, Track track) {
  final handler = audioHandler;
  if (handler is! SpotiDuckAudioHandler) {
    throw StateError('The active audio handler cannot play a custom queue');
  }
  return handler.playTracks(queue, track);
}

List<Track> get activeTrackQueue {
  final handler = audioHandler;
  return handler is SpotiDuckAudioHandler
      ? List<Track>.of(handler.tracks)
      : const <Track>[];
}

class SpotiDuckAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer();
  final List<Track> tracks = List.of(demoCatalog);
  final List<Track> _catalogTracks = List.of(demoCatalog);
  Future<void>? _sessionSetup;
  Timer? _sleepTimer;
  bool _shuffleEnabled = false;
  AudioServiceRepeatMode _repeatMode = AudioServiceRepeatMode.none;
  int index = 0;

  SpotiDuckAudioHandler() {
    player.playbackEventStream.listen(_broadcastState);
    player.currentIndexStream.listen((currentIndex) {
      if (currentIndex == null ||
          currentIndex < 0 ||
          currentIndex >= tracks.length) {
        return;
      }
      index = currentIndex;
      final track = tracks[index];
      mediaItem.add(_toMediaItem(track));
    });
    player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) unawaited(skipToNext());
    });
  }

  void setCatalogTracks(List<Track> catalog) {
    _catalogTracks
      ..clear()
      ..addAll(catalog);
    if (player.processingState == ProcessingState.idle) {
      tracks
        ..clear()
        ..addAll(catalog);
      queue.value = tracks.map(_toMediaItem).toList();
    }
  }

  Future<void> playTrack(Track track) async {
    final selectedSource = _catalogTracks
        .where((candidate) => candidate.isLocal == track.isLocal)
        .toList();
    await playTracks(selectedSource, track);
  }

  Future<void> playTracks(List<Track> queueTracks, Track track) async {
    await (_sessionSetup ??= _configureAudioSession());
    if (queueTracks.isEmpty) {
      throw ArgumentError.value(
        queueTracks,
        'queueTracks',
        'Queue cannot be empty',
      );
    }
    final selectedQueue = List<Track>.of(queueTracks);
    tracks
      ..clear()
      ..addAll(selectedQueue);
    index = tracks.indexWhere((item) => item.id == track.id);
    if (index < 0) {
      tracks.add(track);
      index = tracks.length - 1;
    }
    queue.value = tracks.map(_toMediaItem).toList();
    mediaItem.add(_toMediaItem(track));
    final children = await Future.wait(
      tracks.map(
        (item) async => AudioSource.uri(Uri.parse(await _offlineUrl(item))),
      ),
    );
    await player.setAudioSources(children, initialIndex: index, preload: true);
    final duration = player.duration;
    if (duration != null) {
      mediaItem.add(_toMediaItem(track).copyWith(duration: duration));
    }
    await player.play();
  }

  Future<void> _configureAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.becomingNoisyEventStream.listen((_) => player.pause());
    session.interruptionEventStream.listen((event) {
      if (event.begin) {
        if (event.type == AudioInterruptionType.unknown ||
            event.type == AudioInterruptionType.pause ||
            event.type == AudioInterruptionType.duck) {
          player.pause();
        }
      }
    });
  }

  MediaItem _toMediaItem(Track track) => MediaItem(
    id: track.id,
    title: track.title,
    artist: track.artist,
    album: track.album,
    artUri: track.artUrl.isEmpty ? null : Uri.parse(track.artUrl),
    duration: track.durationMs == null
        ? null
        : Duration(milliseconds: track.durationMs!),
    extras: {'url': track.url},
  );

  Future<String> _offlineUrl(Track track) async {
    final uri = Uri.parse(track.url);
    if (uri.scheme != 'http' && uri.scheme != 'https') return track.url;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/offline-${track.id}.mp3');
    return file.existsSync() ? file.path : track.url;
  }

  void _broadcastState(PlaybackEvent event) {
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          player.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[player.processingState]!,
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        repeatMode: _repeatMode,
        shuffleMode: _shuffleEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == 'playTrack') {
      final trackId = extras?['id'] as String?;
      for (final track in _catalogTracks) {
        if (track.id == trackId) {
          await playTrack(track);
          return;
        }
      }
      throw ArgumentError.value(trackId, 'id', 'Unknown track');
    }
    if (name == 'toggleShuffle') {
      _shuffleEnabled = !_shuffleEnabled;
      await player.setShuffleModeEnabled(_shuffleEnabled);
      _broadcastState(player.playbackEvent);
    }
    if (name == 'toggleRepeat') {
      if (_repeatMode == AudioServiceRepeatMode.none) {
        _repeatMode = AudioServiceRepeatMode.all;
        await player.setLoopMode(LoopMode.all);
      } else if (_repeatMode == AudioServiceRepeatMode.all) {
        _repeatMode = AudioServiceRepeatMode.one;
        await player.setLoopMode(LoopMode.one);
      } else {
        _repeatMode = AudioServiceRepeatMode.none;
        await player.setLoopMode(LoopMode.off);
      }
      _broadcastState(player.playbackEvent);
    }
    if (name == 'sleepTimer') {
      _sleepTimer?.cancel();
      final seconds = extras?['seconds'] as int?;
      final minutes = extras?['minutes'] as int?;
      if (seconds != null && seconds > 0) {
        _sleepTimer = Timer(Duration(seconds: seconds), pause);
      } else if (minutes != null && minutes > 0) {
        _sleepTimer = Timer(Duration(minutes: minutes), pause);
      }
    }
    return null;
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    _sleepTimer?.cancel();
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() => player.seekToNext();

  @override
  Future<void> skipToPrevious() async {
    if (player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
      return;
    }
    await player.seekToPrevious();
  }
}
