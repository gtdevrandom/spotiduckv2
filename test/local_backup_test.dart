import 'package:flutter_test/flutter_test.dart';
import 'package:spoti_duck/local_backup.dart';

void main() {
  test('backup round trip preserves playlists and local preferences', () {
    const backup = LocalBackupData(
      playlists: {
        'Road trip': ['track1', 'track2'],
      },
      favorites: ['track2'],
      searchHistory: ['artist name'],
      sleepMinutes: 30,
    );

    final restored = LocalBackupData.fromJson(backup.toJson());

    expect(restored.playlists, backup.playlists);
    expect(restored.favorites, backup.favorites);
    expect(restored.searchHistory, backup.searchHistory);
    expect(restored.sleepMinutes, backup.sleepMinutes);
  });

  test('legacy playlist-only backup remains importable', () {
    final restored = LocalBackupData.fromJson(
      '{"playlists":{"Old list":["track1"]}}',
    );

    expect(restored.playlists, {
      'Old list': ['track1'],
    });
    expect(restored.favorites, isEmpty);
    expect(restored.searchHistory, isEmpty);
    expect(restored.sleepMinutes, 0);
  });

  test('backup validation rejects malformed playlist and preference data', () {
    for (final source in [
      '{"playlists":{"List":[1]}}',
      '{"playlists":{},"favorites":["ok",1]}',
      '{"playlists":{},"sleep_minutes":45}',
      '{"version":2,"playlists":{}}',
    ]) {
      expect(
        () => LocalBackupData.fromJson(source),
        throwsFormatException,
        reason: source,
      );
    }
  });
}
