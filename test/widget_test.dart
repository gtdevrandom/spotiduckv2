import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spoti_duck/app.dart';
import 'package:spoti_duck/audio_handler.dart';
import 'package:spoti_duck/catalog.dart';
import 'package:spoti_duck/media_library.dart';
import 'package:spoti_duck/spotify_service.dart';

class _TestAudioHandler extends BaseAudioHandler {
  final List<Map<String, Object?>> customActions = [];

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    customActions.add({'name': name, 'extras': extras});
    return null;
  }
}

late _TestAudioHandler _testAudioHandler;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _testAudioHandler = _TestAudioHandler();
    audioHandler = _testAudioHandler;
    MediaLibrary.tracks.value = List.of(demoCatalog);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.spotiduck.app/media'),
          null,
        );
  });

  testWidgets('search filters the demo catalog', (tester) async {
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.text('Recherche'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Luna');
    await tester.pump(const Duration(milliseconds: 301));

    expect(find.text('Midnight Drive'), findsOneWidget);
    expect(find.text('Afterglow'), findsNothing);
  });

  testWidgets('main search clearly separates local and Spotify sources', (
    tester,
  ) async {
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.text('Recherche'));
    await tester.pumpAndSettle();

    expect(find.text('Local + démos'), findsOneWidget);
    await tester.tap(find.text('Spotify'));
    await tester.pumpAndSettle();

    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Artistes'), findsOneWidget);
    expect(find.text('Recherche Spotify : Titres.'), findsOneWidget);
  });

  testWidgets('Spotify account can be configured from settings', (
    tester,
  ) async {
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();

    expect(find.text('Client ID Spotify'), findsOneWidget);
    expect(find.text('Connecter Spotify'), findsOneWidget);
    expect(find.textContaining('spotiduck://callback'), findsOneWidget);
  });

  testWidgets('saved sleep timer is re-armed using its remaining duration', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sleep_minutes': 30,
      'sleep_timer_deadline_ms': DateTime.now()
          .add(const Duration(minutes: 4))
          .millisecondsSinceEpoch,
    });

    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();

    final timerAction = _testAudioHandler.customActions.single;
    expect(timerAction['name'], 'sleepTimer');
    expect((timerAction['extras'] as Map)['seconds'], 240);
  });

  testWidgets('imported backup refreshes the existing library page', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.spotiduck.app/settings'),
          (call) async {
            if (call.method == 'importBackup') {
              return '{"version":1,"playlists":{"Imported":["track1"]},'
                  '"favorites":["track1"],"search_history":["artist"],'
                  '"sleep_minutes":0}';
            }
            return null;
          },
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.spotiduck.app/settings'),
            null,
          ),
    );

    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importer une sauvegarde'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bibliothèque'));
    await tester.pumpAndSettle();

    expect(find.text('Imported'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('favorites'), ['track1']);
    expect(prefs.getStringList('search_history'), ['artist']);
  });

  testWidgets('local playlist creation is available from the library', (
    tester,
  ) async {
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.text('Bibliothèque'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Essai');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(find.text('Essai'), findsOneWidget);
  });

  testWidgets('library exposes saved local favorites', (tester) async {
    SharedPreferences.setMockInitialValues({
      'favorites': [demoCatalog.first.id],
    });
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.text('Bibliothèque'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();

    expect(find.text(demoCatalog.first.title), findsOneWidget);
  });

  testWidgets('player favorite control persists and reflects its state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FullPlayer(
            item: const MediaItem(id: '1', title: 'Track'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
    expect(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.getStringList('favorites'),
      ),
      completion(['1']),
    );
  });

  test('device scan adds local audio items to the catalog', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.spotiduck.app/media'),
          (call) async {
            if (call.method == 'requestAudioPermission') return true;
            if (call.method == 'queryAudio') {
              return [
                {
                  'id': '42',
                  'title': 'Local track',
                  'artist': 'Local artist',
                  'album': 'Local album',
                  'durationMs': 180000,
                  'uri': 'content://media/external/audio/media/42',
                  'artUri': 'content://media/external/audio/albumart/7',
                },
              ];
            }
            return null;
          },
        );

    expect(await MediaLibrary.scanDevice(), isTrue);
    final localTrack = MediaLibrary.tracks.value.singleWhere(
      (track) => track.isLocal,
    );

    expect(localTrack.id, 'local:42');
    expect(localTrack.url, 'content://media/external/audio/media/42');
    expect(localTrack.album, 'Local album');
    expect(localTrack.durationMs, 180000);
  });

  test('device scan does not query audio when permission is denied', () async {
    var queriedAudio = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.spotiduck.app/media'),
          (call) async {
            if (call.method == 'requestAudioPermission') return false;
            if (call.method == 'queryAudio') queriedAudio = true;
            return null;
          },
        );

    expect(await MediaLibrary.scanDevice(), isFalse);
    expect(queriedAudio, isFalse);
    expect(MediaLibrary.tracks.value.any((track) => track.isLocal), isFalse);
  });

  test('Spotify playlist item maps track metadata', () {
    final track = SpotifyTrack.fromPlaylistItem({
      'item': {
        'id': 'track123',
        'uri': 'spotify:track:track123',
        'type': 'track',
        'name': 'Song title',
        'duration_ms': 198000,
        'artists': [
          {'name': 'Artist'},
        ],
        'album': {
          'name': 'Album',
          'images': [
            {'url': 'https://images.example/cover.jpg'},
          ],
        },
      },
    });

    expect(track, isNotNull);
    expect(track!.name, 'Song title');
    expect(track.artist, 'Artist');
    expect(track.album, 'Album');
    expect(track.durationMs, 198000);
    expect(track.uri, 'spotify:track:track123');
  });

  test('Spotify album and artist results map catalog metadata', () {
    final album = SpotifyAlbum.fromJson({
      'id': 'album123',
      'name': 'Album title',
      'total_tracks': 12,
      'artists': [
        {'name': 'Artist'},
      ],
      'images': [
        {'url': 'https://images.example/album.jpg'},
      ],
    });
    final artist = SpotifyArtist.fromJson({
      'id': 'artist123',
      'name': 'Artist',
      'images': [
        {'url': 'https://images.example/artist.jpg'},
      ],
    });

    expect(album.id, 'album123');
    expect(album.artist, 'Artist');
    expect(album.trackCount, 12);
    expect(artist.id, 'artist123');
    expect(artist.imageUrl, 'https://images.example/artist.jpg');
  });

  test('Spotify playlist results include owner and track count', () {
    final playlist = SpotifyPlaylist.fromJson({
      'id': 'playlist123',
      'name': 'My playlist',
      'tracks': {'total': 24},
      'owner': {'id': 'user123', 'display_name': 'Listener'},
    });

    expect(playlist.id, 'playlist123');
    expect(playlist.ownerId, 'user123');
    expect(playlist.owner, 'Listener');
    expect(playlist.trackCount, 24);
  });

  test('Spotify playback state maps shuffle, repeat, and progress', () {
    final playback = SpotifyPlayback.fromJson({
      'is_playing': true,
      'progress_ms': 45000,
      'shuffle_state': true,
      'repeat_state': 'track',
      'item': {
        'id': 'track123',
        'uri': 'spotify:track:track123',
        'type': 'track',
        'name': 'Song title',
        'duration_ms': 180000,
        'artists': [
          {'name': 'Artist'},
        ],
        'album': {'name': 'Album'},
      },
      'device': {'id': 'device123', 'name': 'Phone'},
    });

    expect(playback.isPlaying, isTrue);
    expect(playback.progressMs, 45000);
    expect(playback.shuffleEnabled, isTrue);
    expect(playback.repeatState, 'track');
    expect(playback.deviceName, 'Phone');
  });

  test('Spotify playlist items omit episodes', () {
    expect(
      SpotifyTrack.fromPlaylistItem({
        'item': {'id': 'episode123', 'type': 'episode'},
      }),
      isNull,
    );
  });
}
