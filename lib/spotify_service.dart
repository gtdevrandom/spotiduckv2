import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class SpotifyException implements Exception {
  const SpotifyException(this.message);

  final String message;

  @override
  String toString() => message;
}

typedef SpotifyAuthenticator = Future<String> Function({
  required String url,
  required String callbackUrlScheme,
});

abstract class SpotifyTokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class _SecureSpotifyTokenStore implements SpotifyTokenStore {
  const _SecureSpotifyTokenStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SpotifyPlaylist {
  const SpotifyPlaylist({
    required this.id,
    required this.name,
    required this.trackCount,
    required this.imageUrl,
    required this.owner,
    required this.ownerId,
  });

  final String id;
  final String name;
  final int trackCount;
  final String imageUrl;
  final String owner;
  final String ownerId;

  factory SpotifyPlaylist.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Playlist Spotify invalide');
    }
    final owner = json['owner'];
    final images = json['images'];
    final items = json['items'] ?? json['tracks'];
    return SpotifyPlaylist(
      id: id,
      name: name,
      trackCount: items is Map ? _integer(items['total']) : 0,
      imageUrl: _firstImage(images),
      owner: owner is Map && owner['display_name'] is String
          ? owner['display_name'] as String
          : '',
      ownerId: owner is Map && owner['id'] is String
          ? owner['id'] as String
          : '',
    );
  }
}

class SpotifyTrack {
  const SpotifyTrack({
    required this.id,
    required this.name,
    required this.artist,
    required this.album,
    required this.imageUrl,
    required this.uri,
    required this.durationMs,
  });

  final String id;
  final String name;
  final String artist;
  final String album;
  final String imageUrl;
  final String uri;
  final int durationMs;

  factory SpotifyTrack.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final uri = json['uri'];
    final name = json['name'];
    if (id is! String || uri is! String || name is! String) {
      throw const FormatException('Titre Spotify invalide');
    }
    final artists = json['artists'];
    final albumData = json['album'];
    final albumImages = albumData is Map ? albumData['images'] : null;
    return SpotifyTrack(
      id: id,
      name: name,
      artist: artists is List
          ? artists
                .whereType<Map>()
                .map((artist) => artist['name'])
                .whereType<String>()
                .join(', ')
          : '',
      album: albumData is Map && albumData['name'] is String
          ? albumData['name'] as String
          : '',
      imageUrl: _firstImage(albumImages),
      uri: uri,
      durationMs: _integer(json['duration_ms']),
    );
  }

  static SpotifyTrack? fromPlaylistItem(Object? value) {
    if (value is! Map) return null;
    final item = value['item'] ?? value['track'];
    if (item is! Map ||
        item['type'] == 'episode' ||
        item['id'] is! String ||
        item['uri'] is! String ||
        item['name'] is! String) {
      return null;
    }
    return SpotifyTrack.fromJson(Map<String, dynamic>.from(item));
  }
}

class SpotifyAlbum {
  const SpotifyAlbum({
    required this.id,
    required this.name,
    required this.artist,
    required this.imageUrl,
    required this.trackCount,
  });

  final String id;
  final String name;
  final String artist;
  final String imageUrl;
  final int trackCount;

  factory SpotifyAlbum.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Album Spotify invalide.');
    }
    final artists = json['artists'];
    return SpotifyAlbum(
      id: id,
      name: name,
      artist: artists is List
          ? artists
                .whereType<Map>()
                .map((artist) => artist['name'])
                .whereType<String>()
                .join(', ')
          : '',
      imageUrl: _firstImage(json['images']),
      trackCount: _integer(json['total_tracks']),
    );
  }
}

class SpotifyArtist {
  const SpotifyArtist({
    required this.id,
    required this.name,
    required this.imageUrl,
  });

  final String id;
  final String name;
  final String imageUrl;

  factory SpotifyArtist.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Artiste Spotify invalide.');
    }
    return SpotifyArtist(
      id: id,
      name: name,
      imageUrl: _firstImage(json['images']),
    );
  }
}

class SpotifyDevice {
  const SpotifyDevice({
    required this.id,
    required this.name,
    required this.type,
    required this.isActive,
  });

  final String id;
  final String name;
  final String type;
  final bool isActive;

  factory SpotifyDevice.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String) {
      throw const FormatException('Appareil Spotify invalide');
    }
    return SpotifyDevice(
      id: id,
      name: json['name'] is String ? json['name'] as String : 'Appareil',
      type: json['type'] is String ? json['type'] as String : '',
      isActive: json['is_active'] == true,
    );
  }
}

class SpotifyPlayback {
  const SpotifyPlayback({
    required this.isPlaying,
    required this.track,
    required this.progressMs,
    required this.deviceName,
    required this.deviceId,
    required this.shuffleEnabled,
    required this.repeatState,
  });

  final bool isPlaying;
  final SpotifyTrack? track;
  final int progressMs;
  final String deviceName;
  final String? deviceId;
  final bool shuffleEnabled;
  final String repeatState;

  factory SpotifyPlayback.fromJson(Map<String, dynamic> json) {
    final item = json['item'];
    final device = json['device'];
    return SpotifyPlayback(
      isPlaying: json['is_playing'] == true,
      track: item is Map ? SpotifyTrack.fromPlaylistItem({'item': item}) : null,
      progressMs: _integer(json['progress_ms']),
      deviceName: device is Map && device['name'] is String
          ? device['name'] as String
          : '',
      deviceId: device is Map && device['id'] is String
          ? device['id'] as String
          : null,
      shuffleEnabled: json['shuffle_state'] == true,
      repeatState: json['repeat_state'] is String
          ? json['repeat_state'] as String
          : 'off',
    );
  }
}

class SpotifyService {
  SpotifyService({
    http.Client? httpClient,
    SpotifyTokenStore? tokenStore,
    SpotifyAuthenticator? authenticator,
  }) : _httpClient = httpClient ?? http.Client(),
       _tokenStore = tokenStore ?? const _SecureSpotifyTokenStore(),
       _authenticator = authenticator ?? _authenticateWithBrowser;

  static const _requestTimeout = Duration(seconds: 20);
  static final SpotifyService instance = SpotifyService();
  static final ValueNotifier<bool> connectionChanges = ValueNotifier(false);

  static const callbackScheme = 'spotiduck';
  static const redirectUri = 'spotiduck://callback';
  static const _scope = [
    'playlist-read-private',
    'playlist-read-collaborative',
    'playlist-modify-private',
    'playlist-modify-public',
    'user-library-read',
    'user-library-modify',
    'user-read-recently-played',
    'user-read-private',
    'user-read-playback-state',
    'user-modify-playback-state',
  ];

  static const _refreshTokenKey = 'spotify_refresh_token';
  static const _accessTokenKey = 'spotify_access_token';
  static const _expiresAtKey = 'spotify_access_expires_at';
  static const _clientIdKey = 'spotify_client_id';

  final http.Client _httpClient;
  final SpotifyTokenStore _tokenStore;
  final SpotifyAuthenticator _authenticator;

  Future<void> connect(String clientId) async {
    final normalizedClientId = clientId.trim();
    if (normalizedClientId.isEmpty) {
      throw const SpotifyException(
        'Saisis le Client ID de ton application Spotify.',
      );
    }

    final verifier = _randomUrlSafe(64);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlSafe(32);
    final authorizationUri = Uri.https('accounts.spotify.com', '/authorize', {
      'client_id': normalizedClientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
      'scope': _scope.join(' '),
      'state': state,
      'code_challenge_method': 'S256',
      'code_challenge': challenge,
    });
    final callback = Uri.parse(
      await _authenticator(
        url: authorizationUri.toString(),
        callbackUrlScheme: callbackScheme,
      ),
    );
    if (callback.scheme != callbackScheme || callback.host != 'callback') {
      throw const SpotifyException('Le callback Spotify est invalide.');
    }
    final callbackError = callback.queryParameters['error'];
    if (callbackError != null) {
      throw SpotifyException('Spotify a refusé la connexion : $callbackError');
    }
    if (callback.queryParameters['state'] != state) {
      throw const SpotifyException(
        'La réponse de connexion Spotify est invalide.',
      );
    }
    final code = callback.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const SpotifyException(
        'Spotify n’a pas renvoyé de code d’autorisation.',
      );
    }

    final tokens = await _requestTokens({
      'client_id': normalizedClientId,
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': redirectUri,
      'code_verifier': verifier,
    });
    await _saveTokens(tokens, normalizedClientId);
    connectionChanges.value = true;
  }

  Future<void> disconnect() async {
    await _tokenStore.delete(_refreshTokenKey);
    await _tokenStore.delete(_accessTokenKey);
    await _tokenStore.delete(_expiresAtKey);
    await _tokenStore.delete(_clientIdKey);
    connectionChanges.value = false;
  }

  Future<bool> isConnected() async =>
      (await _tokenStore.read(_refreshTokenKey)) != null;

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _request('GET', _apiUri('/v1/me'));
    return _decodeObject(response.body);
  }

  Future<List<SpotifyPlaylist>> getPlaylists() async {
    final rows = await _getAllItems('/v1/me/playlists');
    return rows.map(SpotifyPlaylist.fromJson).toList(growable: false);
  }

  Future<SpotifyPlaylist> createPlaylist(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const SpotifyException(
        'Le nom de la playlist ne peut pas être vide.',
      );
    }
    final response = await _request(
      'POST',
      _apiUri('/v1/me/playlists'),
      body: {'name': normalizedName, 'public': false},
    );
    return SpotifyPlaylist.fromJson(_decodeObject(response.body));
  }

  Future<void> addTrackToPlaylist(String playlistId, String trackUri) async {
    _validateId(playlistId);
    if (!trackUri.startsWith('spotify:track:')) {
      throw const SpotifyException('URI de titre Spotify invalide.');
    }
    await _request(
      'POST',
      _apiUri('/v1/playlists/$playlistId/items'),
      body: {
        'uris': [trackUri],
      },
    );
  }

  Future<void> removeTrackFromPlaylist(
    String playlistId,
    String trackUri,
  ) async {
    _validateId(playlistId);
    if (!trackUri.startsWith('spotify:track:')) {
      throw const SpotifyException('URI de titre Spotify invalide.');
    }
    await _request(
      'DELETE',
      _apiUri('/v1/playlists/$playlistId/items'),
      body: {
        'items': [
          {'uri': trackUri},
        ],
      },
    );
  }

  Future<void> renamePlaylist(String playlistId, String name) async {
    _validateId(playlistId);
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const SpotifyException(
        'Le nom de la playlist ne peut pas être vide.',
      );
    }
    await _request(
      'PUT',
      _apiUri('/v1/playlists/$playlistId'),
      body: {'name': normalizedName},
    );
  }

  Future<void> unfollowPlaylist(String playlistId) async {
    _validateId(playlistId);
    await _request('DELETE', _apiUri('/v1/playlists/$playlistId/followers'));
  }

  Future<List<SpotifyTrack>> getPlaylistTracks(String playlistId) async {
    _validateId(playlistId);
    final rows = await _getAllItems('/v1/playlists/$playlistId/items');
    return rows
        .map(SpotifyTrack.fromPlaylistItem)
        .whereType<SpotifyTrack>()
        .toList(growable: false);
  }

  Future<List<SpotifyTrack>> getSavedTracks() async {
    final rows = await _getAllItems('/v1/me/tracks');
    return rows
        .map(SpotifyTrack.fromPlaylistItem)
        .whereType<SpotifyTrack>()
        .toList(growable: false);
  }

  Future<void> setTrackSaved(String trackId, {required bool saved}) async {
    _validateId(trackId);
    await _request(
      saved ? 'PUT' : 'DELETE',
      _apiUri('/v1/me/tracks', {'ids': trackId}),
    );
  }

  Future<List<SpotifyTrack>> getRecentlyPlayed() async {
    final response = await _request(
      'GET',
      _apiUri('/v1/me/player/recently-played', {'limit': '50'}),
    );
    final rows = _decodeObject(response.body)['items'];
    if (rows is! List) {
      throw const FormatException(
        'La réponse des écoutes récentes est invalide.',
      );
    }
    return rows
        .map(SpotifyTrack.fromPlaylistItem)
        .whereType<SpotifyTrack>()
        .toList(growable: false);
  }

  Future<List<SpotifyTrack>> searchTracks(String query) async {
    final rows = await _searchItems(query, 'track');
    return rows.map(SpotifyTrack.fromJson).toList(growable: false);
  }

  Future<List<SpotifyAlbum>> searchAlbums(String query) async {
    final rows = await _searchItems(query, 'album');
    return rows.map(SpotifyAlbum.fromJson).toList(growable: false);
  }

  Future<List<SpotifyArtist>> searchArtists(String query) async {
    final rows = await _searchItems(query, 'artist');
    return rows.map(SpotifyArtist.fromJson).toList(growable: false);
  }

  Future<List<SpotifyPlaylist>> searchPlaylists(String query) async {
    final rows = await _searchItems(query, 'playlist');
    return rows.map(SpotifyPlaylist.fromJson).toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _searchItems(
    String query,
    String type,
  ) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    final response = await _request(
      'GET',
      _apiUri('/v1/search', {'q': normalized, 'type': type, 'limit': '30'}),
    );
    final results = _decodeObject(
      response.body,
    )[type == 'track' ? 'tracks' : '${type}s'];
    final rows = results is Map ? results['items'] : null;
    if (rows is! List) {
      throw const FormatException(
        'La réponse de recherche Spotify est invalide.',
      );
    }
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<List<SpotifyDevice>> getDevices() async {
    final response = await _request('GET', _apiUri('/v1/me/player/devices'));
    final rows = _decodeObject(response.body)['devices'];
    if (rows is! List) {
      throw const FormatException(
        'La réponse des appareils Spotify est invalide.',
      );
    }
    return rows
        .whereType<Map>()
        .map((row) => SpotifyDevice.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> transferPlayback(String deviceId) async {
    if (deviceId.isEmpty) {
      throw const SpotifyException('Identifiant d’appareil Spotify invalide.');
    }
    await _request(
      'PUT',
      _apiUri('/v1/me/player'),
      body: {
        'device_ids': [deviceId],
        'play': false,
      },
    );
  }

  Future<SpotifyPlayback?> getPlayback() async {
    final response = await _request('GET', _apiUri('/v1/me/player'));
    if (response.statusCode == 204 || response.body.isEmpty) return null;
    return SpotifyPlayback.fromJson(_decodeObject(response.body));
  }

  Future<void> playTrack(String uri, {String? deviceId}) async {
    if (!uri.startsWith('spotify:track:')) {
      throw const SpotifyException('URI de titre Spotify invalide.');
    }
    final query = deviceId == null ? null : {'device_id': deviceId};
    await _request(
      'PUT',
      _apiUri('/v1/me/player/play', query),
      body: {
        'uris': [uri],
      },
    );
  }

  Future<void> playPlaylist(String playlistId) async {
    _validateId(playlistId);
    await _request(
      'PUT',
      _apiUri('/v1/me/player/play'),
      body: {'context_uri': 'spotify:playlist:$playlistId'},
    );
  }

  Future<void> playAlbum(String albumId) async {
    _validateId(albumId);
    await _request(
      'PUT',
      _apiUri('/v1/me/player/play'),
      body: {'context_uri': 'spotify:album:$albumId'},
    );
  }

  Future<void> seekToPosition(int positionMs, {String? deviceId}) async {
    if (positionMs < 0) {
      throw const SpotifyException('Position de lecture invalide.');
    }
    final query = {'position_ms': '$positionMs'};
    if (deviceId != null) query['device_id'] = deviceId;
    await _request('PUT', _apiUri('/v1/me/player/seek', query));
  }

  Future<void> setShuffle(bool enabled, {String? deviceId}) async {
    final query = {'state': '$enabled'};
    if (deviceId != null) query['device_id'] = deviceId;
    await _request('PUT', _apiUri('/v1/me/player/shuffle', query));
  }

  Future<void> setRepeatMode(String mode, {String? deviceId}) async {
    if (!const {'off', 'context', 'track'}.contains(mode)) {
      throw const SpotifyException('Mode de répétition Spotify invalide.');
    }
    final query = {'state': mode};
    if (deviceId != null) query['device_id'] = deviceId;
    await _request('PUT', _apiUri('/v1/me/player/repeat', query));
  }

  Future<void> pause({String? deviceId}) async {
    await _request('PUT', _playerUri('/pause', deviceId));
  }

  Future<void> resume({String? deviceId}) async {
    await _request('PUT', _playerUri('/play', deviceId));
  }

  Future<void> skipNext({String? deviceId}) async {
    await _request('POST', _playerUri('/next', deviceId));
  }

  Future<void> skipPrevious({String? deviceId}) async {
    await _request('POST', _playerUri('/previous', deviceId));
  }

  Future<http.Response> _request(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
  }) => _requestResponse(method, uri, body: body);

  Future<http.Response> _requestResponse(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    bool retryUnauthorized = true,
  }) async {
    if (uri.scheme != 'https' || uri.host != 'api.spotify.com') {
      throw const SpotifyException('URL Spotify non autorisée.');
    }
    final accessToken = await _validAccessToken();
    final response = await _send(method, uri, accessToken, body);
    if (response.statusCode == 401 && retryUnauthorized) {
      await _refreshAccessToken();
      return _requestResponse(
        method,
        uri,
        body: body,
        retryUnauthorized: false,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SpotifyException(_errorMessage(response));
    }
    return response;
  }

  Future<http.Response> _send(
    String method,
    Uri uri,
    String accessToken,
    Map<String, Object?>? body,
  ) {
    final headers = {
      'Authorization': 'Bearer $accessToken',
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };
    final encodedBody = body == null ? null : jsonEncode(body);
    switch (method) {
      case 'GET':
        return _withTimeout(_httpClient.get(uri, headers: headers));
      case 'POST':
        return _withTimeout(
          _httpClient.post(uri, headers: headers, body: encodedBody),
        );
      case 'PUT':
        return _withTimeout(
          _httpClient.put(uri, headers: headers, body: encodedBody),
        );
      case 'DELETE':
        return _withTimeout(
          _httpClient.delete(uri, headers: headers, body: encodedBody),
        );
      default:
        throw ArgumentError.value(method, 'method', 'Unsupported HTTP method');
    }
  }

  Future<String> _validAccessToken() async {
    final token = await _tokenStore.read(_accessTokenKey);
    final expiresAt = int.tryParse(
      (await _tokenStore.read(_expiresAtKey)) ?? '',
    );
    if (token != null &&
        expiresAt != null &&
        expiresAt > DateTime.now().millisecondsSinceEpoch + 60000) {
      return token;
    }
    return _refreshAccessToken();
  }

  Future<String> _refreshAccessToken() async {
    final refreshToken = await _tokenStore.read(_refreshTokenKey);
    final clientId = await _tokenStore.read(_clientIdKey);
    if (refreshToken == null || clientId == null) {
      throw const SpotifyException('Reconnecte ton compte Spotify.');
    }
    final response = await _withTimeout(
      _httpClient.post(
        Uri.https('accounts.spotify.com', '/api/token'),
        headers: const {'Accept': 'application/json'},
        body: {
          'client_id': clientId,
          'grant_type': 'refresh_token',
          'refresh_token': refreshToken,
        },
      ),
    );
    if (response.statusCode == 400 || response.statusCode == 401) {
      await disconnect();
      throw const SpotifyException(
        'La session Spotify a expiré. Reconnecte-toi.',
      );
    }
    final tokens = _parseTokenResponse(response);
    await _saveTokens(tokens, clientId, existingRefreshToken: refreshToken);
    return tokens['access_token'] as String;
  }

  Future<Map<String, dynamic>> _requestTokens(
    Map<String, String> parameters,
  ) async {
    final response = await _withTimeout(
      _httpClient.post(
        Uri.https('accounts.spotify.com', '/api/token'),
        headers: const {'Accept': 'application/json'},
        body: parameters,
      ),
    );
    return _parseTokenResponse(response);
  }

  Map<String, dynamic> _parseTokenResponse(http.Response response) {
    final json = _decodeObject(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final description = json['error_description'] ?? json['error'];
      throw SpotifyException(
        description is String
            ? 'Erreur Spotify : $description'
            : 'Échec de l’authentification Spotify (${response.statusCode}).',
      );
    }
    if (json['access_token'] is! String || json['expires_in'] is! num) {
      throw const FormatException(
        'Spotify a renvoyé une réponse de jeton invalide.',
      );
    }
    return json;
  }

  Future<void> _saveTokens(
    Map<String, dynamic> tokens,
    String clientId, {
    String? existingRefreshToken,
  }) async {
    final accessToken = tokens['access_token'];
    final expiresIn = tokens['expires_in'];
    final refreshToken = tokens['refresh_token'] ?? existingRefreshToken;
    if (accessToken is! String ||
        expiresIn is! num ||
        refreshToken is! String) {
      throw const FormatException('Spotify n’a pas fourni les jetons requis.');
    }
    final expiresAt = DateTime.now()
        .add(Duration(seconds: expiresIn.toInt()))
        .millisecondsSinceEpoch
        .toString();
    await _tokenStore.write(_accessTokenKey, accessToken);
    await _tokenStore.write(_refreshTokenKey, refreshToken);
    await _tokenStore.write(_expiresAtKey, expiresAt);
    await _tokenStore.write(_clientIdKey, clientId);
  }

  Future<List<Map<String, dynamic>>> _getAllItems(String path) async {
    var uri = _apiUri(path, {'limit': '50'});
    final items = <Map<String, dynamic>>[];
    while (true) {
      final response = await _requestResponse('GET', uri);
      final json = _decodeObject(response.body);
      final pageItems = json['items'];
      if (pageItems is! List) {
        throw const FormatException('La liste Spotify renvoyée est invalide.');
      }
      items.addAll(
        pageItems.whereType<Map>().map((row) => Map<String, dynamic>.from(row)),
      );
      final next = json['next'];
      if (next is! String) break;
      final nextUri = Uri.tryParse(next);
      if (nextUri == null ||
          nextUri.scheme != 'https' ||
          nextUri.host != 'api.spotify.com') {
        throw const FormatException('La pagination Spotify est invalide.');
      }
      uri = nextUri;
    }
    return items;
  }

  Uri _playerUri(String endpoint, String? deviceId) => _apiUri(
    '/v1/me/player$endpoint',
    deviceId == null ? null : {'device_id': deviceId},
  );

  Uri _apiUri(String path, [Map<String, String>? query]) =>
      Uri.https('api.spotify.com', path, query);

  Map<String, dynamic> _decodeObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const FormatException('Réponse Spotify invalide.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  String _errorMessage(http.Response response) {
    if (response.statusCode == 429) {
      final retryAfter = int.tryParse(response.headers['retry-after'] ?? '');
      return retryAfter == null
          ? 'Spotify limite temporairement les requêtes. Réessaie plus tard.'
          : 'Spotify limite temporairement les requêtes. Réessaie dans $retryAfter secondes.';
    }
    String? detail;
    if (response.body.isNotEmpty) {
      try {
        final json = _decodeObject(response.body);
        final error = json['error'];
        detail = error is Map && error['message'] is String
            ? error['message'] as String
            : error is String
            ? error
            : null;
      } on FormatException {
        detail = null;
      }
    }
    return detail == null
        ? 'Erreur Spotify (${response.statusCode}).'
        : 'Erreur Spotify : $detail';
  }

  Future<http.Response> _withTimeout(Future<http.Response> request) =>
      request.timeout(
        _requestTimeout,
        onTimeout: () => throw const SpotifyException(
          'La requête Spotify a dépassé le délai autorisé. Réessaie.',
        ),
      );

  String _randomUrlSafe(int byteCount) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteCount, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  void _validateId(String id) {
    if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(id)) {
      throw const SpotifyException('Identifiant de playlist Spotify invalide.');
    }
  }
}

Future<String> _authenticateWithBrowser({
  required String url,
  required String callbackUrlScheme,
}) => FlutterWebAuth2.authenticate(
  url: url,
  callbackUrlScheme: callbackUrlScheme,
);

int _integer(Object? value) => value is num ? value.toInt() : 0;

String _firstImage(Object? value) {
  if (value is! List) return '';
  for (final image in value) {
    if (image is Map && image['url'] is String) return image['url'] as String;
  }
  return '';
}
