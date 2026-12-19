import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spoti_duck/spotify_service.dart';

class _MemoryTokenStore implements SpotifyTokenStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

_MemoryTokenStore _validTokens() {
  final store = _MemoryTokenStore();
  store.values.addAll({
    'spotify_access_token': 'access-token',
    'spotify_refresh_token': 'refresh-token',
    'spotify_access_expires_at':
        '${DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch}',
    'spotify_client_id': 'client-id',
  });
  return store;
}

void main() {
  test('OAuth PKCE callback exchanges the code and stores tokens', () async {
    final tokenStore = _MemoryTokenStore();
    final client = MockClient((request) async {
      expect(request.url.host, 'accounts.spotify.com');
      expect(request.url.path, '/api/token');
      expect(request.bodyFields['grant_type'], 'authorization_code');
      expect(request.bodyFields['code_verifier'], isNotEmpty);
      return http.Response(
        jsonEncode({
          'access_token': 'access-token',
          'refresh_token': 'refresh-token',
          'expires_in': 3600,
        }),
        200,
      );
    });
    late Uri authorizationUri;
    final service = SpotifyService(
      httpClient: client,
      tokenStore: tokenStore,
      authenticator: ({required url, required callbackUrlScheme}) async {
        authorizationUri = Uri.parse(url);
        return Uri(
          scheme: callbackUrlScheme,
          host: 'callback',
          queryParameters: {
            'code': 'authorization-code',
            'state': authorizationUri.queryParameters['state'],
          },
        ).toString();
      },
    );

    await service.connect('client-id');

    expect(authorizationUri.queryParameters['code_challenge_method'], 'S256');
    expect(authorizationUri.queryParameters['code_challenge'], isNotEmpty);
    expect(await service.isConnected(), isTrue);
    expect(tokenStore.values['spotify_access_token'], 'access-token');
    client.close();
  });

  test(
    'OAuth rejects a mismatched state without exchanging the code',
    () async {
      var tokenRequests = 0;
      final client = MockClient((_) async {
        tokenRequests++;
        return http.Response('{}', 200);
      });
      final service = SpotifyService(
        httpClient: client,
        tokenStore: _MemoryTokenStore(),
        authenticator: ({required url, required callbackUrlScheme}) async =>
            '$callbackUrlScheme://callback?code=code&state=wrong',
      );

      await expectLater(
        service.connect('client-id'),
        throwsA(
          isA<SpotifyException>().having(
            (error) => error.message,
            'message',
            contains('réponse de connexion'),
          ),
        ),
      );
      expect(tokenRequests, 0);
      client.close();
    },
  );

  test('OAuth rejects a callback with the wrong destination', () async {
    var tokenRequests = 0;
    final client = MockClient((_) async {
      tokenRequests++;
      return http.Response('{}', 200);
    });
    final service = SpotifyService(
      httpClient: client,
      tokenStore: _MemoryTokenStore(),
      authenticator: ({required url, required callbackUrlScheme}) async =>
          'https://callback.example/?code=code&state=wrong',
    );

    await expectLater(
      service.connect('client-id'),
      throwsA(
        isA<SpotifyException>().having(
          (error) => error.message,
          'message',
          contains('callback Spotify'),
        ),
      ),
    );
    expect(tokenRequests, 0);
    client.close();
  });

  test('refresh keeps the existing refresh token', () async {
    final tokenStore = _validTokens()
      ..values['spotify_access_expires_at'] = '0';
    final client = MockClient((request) async {
      if (request.url.path == '/api/token') {
        expect(request.bodyFields['grant_type'], 'refresh_token');
        expect(request.bodyFields['refresh_token'], 'refresh-token');
        return http.Response(
          jsonEncode({'access_token': 'new-access-token', 'expires_in': 3600}),
          200,
        );
      }
      if (request.url.path == '/v1/me') {
        return http.Response(jsonEncode({'id': 'user-id'}), 200);
      }
      return http.Response('{}', 404);
    });
    final service = SpotifyService(httpClient: client, tokenStore: tokenStore);

    expect(await service.getProfile(), isA<Map<String, dynamic>>());
  });

  test('expired OAuth refresh token clears the stored session', () async {
    final tokenStore = _validTokens()
      ..values['spotify_access_expires_at'] = '0';
    final client = MockClient(
      (_) async => http.Response(jsonEncode({'error': 'invalid_grant'}), 400),
    );
    final service = SpotifyService(httpClient: client, tokenStore: tokenStore);

    await expectLater(
      service.getProfile(),
      throwsA(
        isA<SpotifyException>().having(
          (error) => error.message,
          'message',
          contains('session Spotify a expiré'),
        ),
      ),
    );
    expect(await service.isConnected(), isFalse);
    client.close();
  });

  test(
    'search parses results and playlist loading follows pagination',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/v1/search') {
          return http.Response(
            jsonEncode({
              'tracks': {
                'items': [
                  {
                    'id': 'track1',
                    'uri': 'spotify:track:track1',
                    'name': 'Blue Song',
                    'artists': [
                      {'name': 'Artist'},
                    ],
                    'album': {'name': 'Album'},
                    'duration_ms': 100000,
                  },
                ],
              },
            }),
            200,
          );
        }
        if (request.url.queryParameters['offset'] == '50') {
          return http.Response(
            jsonEncode({
              'items': [
                {'id': 'playlist2', 'name': 'Second'},
              ],
              'next': null,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'items': [
              {'id': 'playlist1', 'name': 'First'},
            ],
            'next':
                'https://api.spotify.com/v1/me/playlists?offset=50&limit=50',
          }),
          200,
        );
      });
      final service = SpotifyService(
        httpClient: client,
        tokenStore: _validTokens(),
      );

      final tracks = await service.searchTracks('blue song');
      final playlists = await service.getPlaylists();

      expect(tracks.single.name, 'Blue Song');
      expect(requests.first.url.queryParameters['q'], 'blue song');
      expect(requests.first.url.queryParameters['type'], 'track');
      expect(playlists.map((playlist) => playlist.name), ['First', 'Second']);
      expect(
        requests.where((request) => request.url.path == '/v1/me/playlists'),
        hasLength(2),
      );
      client.close();
    },
  );

  test('Spotify rate limit response surfaces the retry delay', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {'status': 429, 'message': 'Rate limited'},
        }),
        429,
        headers: {'retry-after': '7'},
      ),
    );
    final service = SpotifyService(
      httpClient: client,
      tokenStore: _validTokens(),
    );

    await expectLater(
      service.getProfile(),
      throwsA(
        isA<SpotifyException>().having(
          (error) => error.message,
          'message',
          contains('7 secondes'),
        ),
      ),
    );
    client.close();
  });

  test('Spotify Connect commands use the expected HTTP endpoints', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('', 204);
    });
    final service = SpotifyService(
      httpClient: client,
      tokenStore: _validTokens(),
    );

    await service.playTrack('spotify:track:track1');
    await service.seekToPosition(12000);
    await service.setShuffle(true);
    await service.setRepeatMode('context');

    expect(requests.map((request) => request.url.path), [
      '/v1/me/player/play',
      '/v1/me/player/seek',
      '/v1/me/player/shuffle',
      '/v1/me/player/repeat',
    ]);
    expect(requests.first.body, contains('spotify:track:track1'));
    expect(requests[1].url.queryParameters['position_ms'], '12000');
    expect(requests[2].url.queryParameters['state'], 'true');
    expect(requests[3].url.queryParameters['state'], 'context');
    client.close();
  });
}
