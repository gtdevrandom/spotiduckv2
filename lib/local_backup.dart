import 'dart:convert';

class LocalBackupData {
  const LocalBackupData({
    required this.playlists,
    required this.favorites,
    required this.searchHistory,
    required this.sleepMinutes,
  });

  static const supportedSleepMinutes = {0, 15, 30, 60};

  final Map<String, List<String>> playlists;
  final List<String> favorites;
  final List<String> searchHistory;
  final int sleepMinutes;

  factory LocalBackupData.fromJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('La sauvegarde doit être un objet JSON.');
    }
    final version = decoded['version'];
    if (version != null && version != 1) {
      throw const FormatException('Version de sauvegarde non prise en charge.');
    }
    final rawPlaylists = decoded['playlists'];
    if (rawPlaylists is! Map) {
      throw const FormatException(
        'La sauvegarde ne contient pas de playlists.',
      );
    }
    final playlists = <String, List<String>>{};
    for (final entry in rawPlaylists.entries) {
      if (entry.key is! String ||
          (entry.key as String).trim().isEmpty ||
          entry.value is! List ||
          !(entry.value as List).every((id) => id is String)) {
        throw const FormatException(
          'Une playlist de la sauvegarde est invalide.',
        );
      }
      playlists[entry.key as String] = List<String>.from(entry.value as List);
    }
    final favorites = _stringList(decoded['favorites'], 'favoris');
    final searchHistory = _stringList(decoded['search_history'], 'historique');
    final rawSleepMinutes = decoded['sleep_minutes'] ?? 0;
    if (rawSleepMinutes is! int ||
        !supportedSleepMinutes.contains(rawSleepMinutes)) {
      throw const FormatException('Le réglage du minuteur est invalide.');
    }
    return LocalBackupData(
      playlists: playlists,
      favorites: favorites,
      searchHistory: searchHistory,
      sleepMinutes: rawSleepMinutes,
    );
  }

  String toJson() => jsonEncode({
    'version': 1,
    'playlists': playlists,
    'favorites': favorites,
    'search_history': searchHistory,
    'sleep_minutes': sleepMinutes,
  });

  static List<String> _stringList(Object? value, String label) {
    if (value == null) return const [];
    if (value is! List || !value.every((item) => item is String)) {
      throw FormatException('La liste $label de la sauvegarde est invalide.');
    }
    return List<String>.from(value);
  }
}
