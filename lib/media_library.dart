import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_handler.dart';
import 'catalog.dart';

class MediaLibrary {
  MediaLibrary._();

  static const _channel = MethodChannel('com.spotiduck.app/media');
  static final ValueNotifier<List<Track>> tracks = ValueNotifier<List<Track>>(
    List.of(demoCatalog),
  );

  static Future<Uint8List?> loadArtwork(String uri) =>
      _channel.invokeMethod<Uint8List>('loadArtwork', {'uri': uri});

  static Future<bool> loadIfPermitted() async {
    final granted = await _channel.invokeMethod<bool>('hasAudioPermission');
    if (granted == null) {
      throw const FormatException(
        'Android returned no audio permission status',
      );
    }
    if (!granted) return false;
    await _loadAuthorizedTracks();
    return true;
  }

  static Future<bool> scanDevice() async {
    final granted = await _channel.invokeMethod<bool>('requestAudioPermission');
    if (granted == null) {
      throw const FormatException(
        'Android returned no audio permission status',
      );
    }
    if (!granted) return false;

    await _loadAuthorizedTracks();
    return true;
  }

  static Future<void> _loadAuthorizedTracks() async {
    final rows = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'queryAudio',
    );
    if (rows == null) {
      throw const FormatException('Android returned no local audio list');
    }
    final localTracks = rows.map(_toTrack).toList(growable: false);
    final allTracks = <Track>[...demoCatalog, ...localTracks];
    tracks.value = allTracks;
    final handler = audioHandler;
    if (handler is SpotiDuckAudioHandler) handler.setCatalogTracks(allTracks);
  }

  static Track _toTrack(Map<Object?, Object?> row) {
    final id = row['id'];
    final uri = row['uri'];
    if (id is! String || uri is! String || uri.isEmpty) {
      throw const FormatException(
        'Invalid local audio item returned by Android',
      );
    }

    final artUri = row['artUri'];
    final durationMs = row['durationMs'];
    return Track(
      id: 'local:$id',
      title: _stringOrDefault(row['title'], 'Titre inconnu'),
      artist: _stringOrDefault(row['artist'], 'Artiste inconnu'),
      album: _stringOrDefault(row['album'], 'Album inconnu'),
      url: uri,
      artUrl: artUri is String ? artUri : '',
      isLocal: true,
      durationMs: durationMs is int ? durationMs : null,
    );
  }

  static String _stringOrDefault(Object? value, String fallback) =>
      value is String && value.trim().isNotEmpty ? value : fallback;

  static bool get hasLoadedLocalTracks =>
      tracks.value.any((track) => track.isLocal);
}
