import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';

late AudioHandler audioHandler;

class SpotiDuckAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer();
  final List<Track> tracks = List.of(demoCatalog);
  Future<void>? _sessionSetup;
  int index = 0;

  SpotiDuckAudioHandler() {
    player.playbackEventStream.listen(_broadcastState);
    player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) unawaited(skipToNext());
    });
  }

  Future<void> playTrack(Track track) async {
    await (_sessionSetup ??= _configureAudioSession());
    index = tracks.indexWhere((item) => item.id == track.id);
    if (index < 0) index = 0;
    queue.value = tracks.map(_toMediaItem).toList();
    mediaItem.add(_toMediaItem(track));
    await player.setAudioSource(
      AudioSource.uri(Uri.parse(await _offlineUrl(track))),
      preload: true,
    );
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
  }

  MediaItem _toMediaItem(Track track) => MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        artUri: Uri.parse(track.artUrl),
        extras: {'url': track.url},
      );

  Future<String> _offlineUrl(Track track) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/offline-${track.id}.mp3');
    return file.existsSync() ? file.path : track.url;
  }

  void _broadcastState(PlaybackEvent event) {
    playbackState.add(playbackState.value.copyWith(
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
      repeatMode: AudioServiceRepeatMode.none,
    ));
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'playTrack') {
      final trackId = extras?['id'] as String?;
      for (final track in tracks) {
        if (track.id == trackId) {
          await playTrack(track);
          return;
        }
      }
      throw ArgumentError.value(trackId, 'id', 'Unknown track');
    }
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    index = (index + 1) % tracks.length;
    await playTrack(tracks[index]);
  }

  @override
  Future<void> skipToPrevious() async {
    index = (index - 1 + tracks.length) % tracks.length;
    await playTrack(tracks[index]);
  }
}
