import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spoti_duck/app.dart';
import 'package:spoti_duck/audio_handler.dart';
import 'package:spoti_duck/catalog.dart';
import 'package:spoti_duck/media_library.dart';

class _TestAudioHandler extends BaseAudioHandler {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    audioHandler = _TestAudioHandler();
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
    await tester.pump();

    expect(find.text('Midnight Drive'), findsOneWidget);
    expect(find.text('Afterglow'), findsNothing);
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
}
