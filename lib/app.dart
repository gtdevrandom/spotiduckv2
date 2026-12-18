import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'audio_handler.dart';
import 'catalog.dart';
import 'media_library.dart';
import 'spotify_service.dart';

class SpotiDuckApp extends StatelessWidget {
  const SpotiDuckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpotiDuck',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D0D0F),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF65D6C4),
          surface: Color(0xFF17171B),
        ),
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final pages = const [
      _HomePage(),
      _SearchPage(),
      _LibraryPage(),
      _SettingsPage(),
    ];
    return Scaffold(
      body: IndexedStack(index: page, children: pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: page,
            onDestinationSelected: (value) => setState(() => page = value),
            backgroundColor: const Color(0xFF111114),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Accueil',
              ),
              NavigationDestination(
                icon: Icon(Icons.search),
                label: 'Recherche',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music),
                label: 'Bibliothèque',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Paramètres',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  String selectedFilter = 'Tout';
  bool scanning = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreDeviceLibrary());
  }

  Future<void> _restoreDeviceLibrary() async {
    try {
      await MediaLibrary.loadIfPermitted();
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible de charger la musique locale',
            ),
          ),
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bibliothèque audio invalide : ${error.message}'),
          ),
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Indexation audio Android indisponible : $error'),
          ),
        );
      }
    }
  }

  Future<void> _scanDevice() async {
    if (scanning) return;
    setState(() => scanning = true);
    try {
      final granted = await MediaLibrary.scanDevice();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? '${MediaLibrary.tracks.value.where((track) => track.isLocal).length} titres trouvés sur cet appareil'
                : 'Autorisez l’accès aux fichiers audio pour parcourir votre musique',
          ),
        ),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible de lire la bibliothèque audio',
            ),
          ),
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Réponse de la bibliothèque invalide : ${error.message}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const Text(
                  'Bonjour',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<List<Track>>(
                  valueListenable: MediaLibrary.tracks,
                  builder: (context, tracks, _) {
                    final localCount = tracks
                        .where((track) => track.isLocal)
                        .length;
                    return FilledButton.tonal(
                      onPressed: scanning ? null : _scanDevice,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (scanning)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.library_music),
                          const SizedBox(width: 8),
                          Text(
                            scanning
                                ? 'Analyse en cours…'
                                : localCount == 0
                                ? 'Analyser la musique de mon appareil'
                                : 'Actualiser ma musique · $localCount',
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                const Text(
                  'À écouter',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: ['Tout', 'Titres', 'Albums', 'Artistes']
                      .map(
                        (filter) => ChoiceChip(
                          label: Text(filter),
                          selected: selectedFilter == filter,
                          onSelected: (_) =>
                              setState(() => selectedFilter = filter),
                        ),
                      )
                      .toList(),
                ),
              ]),
            ),
          ),
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              if (selectedFilter == 'Albums' || selectedFilter == 'Artistes') {
                final groupByArtist = selectedFilter == 'Artistes';
                final groups = <String, List<Track>>{};
                for (final track in tracks) {
                  final key = groupByArtist ? track.artist : track.album;
                  groups.putIfAbsent(key, () => []).add(track);
                }
                final entries = groups.entries.toList(growable: false);
                return SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final entry = entries[index];
                    return ListTile(
                      leading: Icon(
                        groupByArtist
                            ? Icons.person_outline
                            : Icons.album_outlined,
                      ),
                      title: Text(entry.key),
                      subtitle: Text('${entry.value.length} titres'),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _TrackCollectionPage(
                            title: entry.key,
                            tracks: entry.value,
                          ),
                        ),
                      ),
                    );
                  }, childCount: entries.length),
                );
              }
              final visibleTracks =
                  (selectedFilter == 'Titres'
                          ? tracks.where((track) => track.isLocal)
                          : tracks)
                      .toList(growable: false);
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => TrackTile(track: visibleTracks[index]),
                  childCount: visibleTracks.length,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SearchPage extends StatefulWidget {
  const _SearchPage();
  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  String query = '';
  List<String> history = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(
          () => history = List<String>.of(
            prefs.getStringList('search_history') ?? const [],
          ),
        );
      }
    });
  }

  Future<void> _submit(String value) async {
    final normalized = value.trim();
    if (normalized.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    history.remove(normalized);
    history.insert(0, normalized);
    history = history.take(8).toList();
    await prefs.setStringList('search_history', history);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  TextField(
                    onChanged: (value) => setState(() => query = value),
                    onSubmitted: _submit,
                    decoration: const InputDecoration(
                      hintText: 'Titres, artistes, albums',
                      prefixIcon: Icon(Icons.search),
                      filled: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (query.isEmpty && history.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: history
                            .map(
                              (term) => ActionChip(
                                label: Text(term),
                                onPressed: () => setState(() => query = term),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final normalizedQuery = query.toLowerCase();
              final results = tracks
                  .where(
                    (track) => '${track.title} ${track.artist} ${track.album}'
                        .toLowerCase()
                        .contains(normalizedQuery),
                  )
                  .toList(growable: false);
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => TrackTile(track: results[index]),
                  childCount: results.length,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TextEntryDialog extends StatefulWidget {
  const _TextEntryDialog({
    required this.title,
    required this.actionLabel,
    this.initialValue = '',
    this.fieldLabel,
  });

  final String title;
  final String actionLabel;
  final String initialValue;
  final String? fieldLabel;

  @override
  State<_TextEntryDialog> createState() => _TextEntryDialogState();
}

class _TextEntryDialogState extends State<_TextEntryDialog> {
  late final TextEditingController controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: controller,
      autofocus: true,
      decoration: widget.fieldLabel == null
          ? null
          : InputDecoration(labelText: widget.fieldLabel),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, controller.text.trim()),
        child: Text(widget.actionLabel),
      ),
    ],
  );
}

class _LibraryPage extends StatefulWidget {
  const _LibraryPage();
  @override
  State<_LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<_LibraryPage> {
  List<String> playlists = ['Ma playlist'];
  Map<String, List<String>> playlistTracks = {'Ma playlist': []};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        final saved = prefs.getString('playlist_data');
        if (saved != null) {
          Object? decoded;
          try {
            decoded = jsonDecode(saved);
          } on FormatException {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Impossible de lire les playlists enregistrées',
                  ),
                ),
              );
            }
            return;
          }
          if (decoded is Map<String, dynamic>) {
            final loaded = <String, List<String>>{};
            for (final entry in decoded.entries) {
              if (entry.value is List &&
                  (entry.value as List).every((id) => id is String)) {
                loaded[entry.key] = (entry.value as List).cast<String>();
              }
            }
            setState(() {
              playlistTracks = loaded;
              playlists = playlistTracks.keys.toList();
            });
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Les données des playlists sont invalides'),
              ),
            );
          }
        } else {
          final legacy = prefs.getStringList('playlists');
          if (legacy != null) {
            setState(() {
              playlists = legacy;
              playlistTracks = {for (final name in legacy) name: <String>[]};
            });
          }
        }
      }
    });
  }

  Future<void> _persistPlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      'playlist_data',
      jsonEncode(playlistTracks),
    );
    if (!saved) {
      throw StateError('Les playlists n’ont pas pu être enregistrées');
    }
  }

  Future<void> _createPlaylist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _TextEntryDialog(
        title: 'Nouvelle playlist',
        actionLabel: 'Créer',
      ),
    );
    if (!mounted) return;
    if (name == null || name.trim().isEmpty) return;
    final normalized = name.trim();
    if (playlists.contains(normalized)) return;
    setState(() {
      playlists.add(normalized);
      playlistTracks[normalized] = [];
    });
    try {
      await _persistPlaylists();
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _savePlaylist(String name, List<String> trackIds) async {
    setState(() => playlistTracks[name] = List.of(trackIds));
    try {
      await _persistPlaylists();
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> renamePlaylist(String name) async {
    final nextName = await showDialog<String>(
      context: context,
      builder: (context) => _TextEntryDialog(
        title: 'Renommer la playlist',
        actionLabel: 'Renommer',
        initialValue: name,
      ),
    );
    if (!mounted ||
        nextName == null ||
        nextName.isEmpty ||
        nextName == name ||
        playlists.contains(nextName)) {
      return;
    }
    setState(() {
      final index = playlists.indexOf(name);
      playlists[index] = nextName;
      playlistTracks[nextName] = playlistTracks.remove(name) ?? const [];
    });
    await _persistPlaylists();
  }

  Future<void> deletePlaylist(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la playlist ?'),
        content: Text('« $name » sera retirée de votre bibliothèque.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      playlists.remove(name);
      playlistTracks.remove(name);
    });
    await _persistPlaylists();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Bibliothèque',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _createPlaylist,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _SpotifyLibrarySection(),
                ListTile(
                  leading: const Icon(Icons.favorite),
                  title: const Text('Favoris'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const _FavoritesPage(),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final albums = <String, List<Track>>{};
              for (final track in tracks) {
                if (track.isLocal) {
                  albums.putIfAbsent(track.album, () => []).add(track);
                }
              }
              final entries = albums.entries.toList(growable: false);
              if (entries.isEmpty) return const SliverToBoxAdapter();
              return SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index == 0) {
                    return const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Albums sur cet appareil',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }
                  final entry = entries[index - 1];
                  return ListTile(
                    leading: const Icon(Icons.album_outlined),
                    title: Text(entry.key),
                    subtitle: Text(
                      '${entry.value.length} titres · ${entry.value.first.artist}',
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _TrackCollectionPage(
                          title: entry.key,
                          tracks: entry.value,
                        ),
                      ),
                    ),
                  );
                }, childCount: entries.length + 1),
              );
            },
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Playlists locales',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final name = playlists[index];
              return ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(name),
                subtitle: Text('${playlistTracks[name]?.length ?? 0} titres'),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Options',
                  onSelected: (value) {
                    if (value == 'rename') renamePlaylist(name);
                    if (value == 'delete') deletePlaylist(name);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renommer')),
                    PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _PlaylistPage(
                      name: name,
                      trackIds: playlistTracks[name] ?? const [],
                      onChanged: _savePlaylist,
                    ),
                  ),
                ),
              );
            }, childCount: playlists.length),
          ),
        ],
      ),
    );
  }
}

class _SpotifyLibrarySection extends StatefulWidget {
  const _SpotifyLibrarySection();

  @override
  State<_SpotifyLibrarySection> createState() => _SpotifyLibrarySectionState();
}

class _SpotifyLibrarySectionState extends State<_SpotifyLibrarySection> {
  bool connected = false;

  @override
  void initState() {
    super.initState();
    SpotifyService.connectionChanges.addListener(_connectionChanged);
    _restoreConnection();
  }

  @override
  void dispose() {
    SpotifyService.connectionChanges.removeListener(_connectionChanged);
    super.dispose();
  }

  Future<void> _restoreConnection() async {
    try {
      final isConnected = await SpotifyService.instance.isConnected();
      SpotifyService.connectionChanges.value = isConnected;
      if (mounted) setState(() => connected = isConnected);
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible de vérifier la session Spotify.',
            ),
          ),
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        _showSpotifyError(context, 'Stockage sécurisé indisponible : $error');
      }
    }
  }

  void _connectionChanged() {
    if (mounted) {
      setState(() => connected = SpotifyService.connectionChanges.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.music_note, color: Color(0xFF1DB954)),
        title: const Text('Spotify'),
        subtitle: Text(
          connected
              ? 'Playlists, titres aimés, recherche et Spotify Connect'
              : 'Connecte ton compte depuis Paramètres',
        ),
        trailing: Icon(connected ? Icons.chevron_right : Icons.link),
        onTap: connected
            ? () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const _SpotifyHomePage(),
                ),
              )
            : null,
      ),
    );
  }
}

class _SpotifyHomePage extends StatefulWidget {
  const _SpotifyHomePage();

  @override
  State<_SpotifyHomePage> createState() => _SpotifyHomePageState();
}

class _SpotifyHomePageState extends State<_SpotifyHomePage> {
  String? profileName;
  String? profileError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await SpotifyService.instance.getProfile();
      if (mounted) {
        setState(() {
          profileName = profile['display_name'] is String
              ? profile['display_name'] as String
              : null;
          profileError = null;
        });
      }
    } on SpotifyException catch (error) {
      if (mounted) setState(() => profileError = error.message);
    } on SocketException catch (error) {
      if (mounted) setState(() => profileError = error.message);
    } on http.ClientException catch (error) {
      if (mounted) setState(() => profileError = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => profileError = error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => profileError = error.message ?? 'Erreur de stockage sécurisé',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            profileName == null ? 'Spotify' : 'Spotify · $profileName',
          ),
          actions: [
            IconButton(
              tooltip: 'Actualiser le profil',
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Playlists'),
              Tab(text: 'Titres aimés'),
              Tab(text: 'Récents'),
              Tab(text: 'Recherche'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (profileError != null)
              ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(profileError!),
                trailing: IconButton(
                  onPressed: _loadProfile,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            const _SpotifyPlaybackBar(),
            const Expanded(
              child: TabBarView(
                children: [
                  _SpotifyPlaylistsTab(),
                  _SpotifyTracksTab(saved: true),
                  _SpotifyTracksTab(saved: false),
                  _SpotifySearchTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotifyPlaylistsTab extends StatefulWidget {
  const _SpotifyPlaylistsTab();

  @override
  State<_SpotifyPlaylistsTab> createState() => _SpotifyPlaylistsTabState();
}

class _SpotifyPlaylistsTabState extends State<_SpotifyPlaylistsTab> {
  late Future<List<SpotifyPlaylist>> playlists;

  @override
  void initState() {
    super.initState();
    playlists = SpotifyService.instance.getPlaylists();
  }

  void _refresh() {
    setState(() => playlists = SpotifyService.instance.getPlaylists());
  }

  Future<void> _createPlaylist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _TextEntryDialog(
        title: 'Nouvelle playlist Spotify',
        actionLabel: 'Créer',
        fieldLabel: 'Nom',
      ),
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    try {
      await SpotifyService.instance.createPlaylist(name);
      if (!mounted) return;
      _refresh();
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de créer la playlist Spotify.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          title: const Text('Tes playlists Spotify'),
          trailing: IconButton(
            tooltip: 'Créer une playlist',
            onPressed: _createPlaylist,
            icon: const Icon(Icons.add),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<SpotifyPlaylist>>(
            future: playlists,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _SpotifyLoadError(
                  error: snapshot.error!,
                  onRetry: _refresh,
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.data!.isEmpty) {
                return const Center(child: Text('Aucune playlist Spotify.'));
              }
              return ListView.builder(
                itemCount: snapshot.data!.length,
                itemBuilder: (context, index) {
                  final playlist = snapshot.data![index];
                  return ListTile(
                    leading: _SpotifyArtwork(url: playlist.imageUrl, size: 52),
                    title: Text(playlist.name, maxLines: 1),
                    subtitle: Text(
                      '${playlist.trackCount} titres'
                      '${playlist.owner.isEmpty ? '' : ' · ${playlist.owner}'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _SpotifyPlaylistPage(playlist: playlist),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SpotifyPlaylistPage extends StatefulWidget {
  const _SpotifyPlaylistPage({required this.playlist});

  final SpotifyPlaylist playlist;

  @override
  State<_SpotifyPlaylistPage> createState() => _SpotifyPlaylistPageState();
}

class _SpotifyPlaylistPageState extends State<_SpotifyPlaylistPage> {
  late Future<List<SpotifyTrack>> tracks;

  @override
  void initState() {
    super.initState();
    tracks = SpotifyService.instance.getPlaylistTracks(widget.playlist.id);
  }

  void _refresh() {
    setState(() {
      tracks = SpotifyService.instance.getPlaylistTracks(widget.playlist.id);
    });
  }

  Future<void> _playPlaylist() async {
    try {
      await SpotifyService.instance.playPlaylist(widget.playlist.id);
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de lancer la playlist Spotify.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.playlist.name),
        actions: [
          IconButton(
            tooltip: 'Lire sur Spotify Connect',
            onPressed: _playPlaylist,
            icon: const Icon(Icons.play_arrow),
          ),
        ],
      ),
      body: FutureBuilder<List<SpotifyTrack>>(
        future: tracks,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _SpotifyLoadError(error: snapshot.error!, onRetry: _refresh);
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.isEmpty) {
            return const Center(
              child: Text('Cette playlist ne contient aucun titre.'),
            );
          }
          return ListView.builder(
            itemCount: snapshot.data!.length,
            itemBuilder: (context, index) =>
                _SpotifyTrackRow(track: snapshot.data![index]),
          );
        },
      ),
    );
  }
}

class _SpotifyTracksTab extends StatefulWidget {
  const _SpotifyTracksTab({required this.saved});

  final bool saved;

  @override
  State<_SpotifyTracksTab> createState() => _SpotifyTracksTabState();
}

class _SpotifyTracksTabState extends State<_SpotifyTracksTab> {
  late Future<List<SpotifyTrack>> tracks;

  Future<List<SpotifyTrack>> _load() => widget.saved
      ? SpotifyService.instance.getSavedTracks()
      : SpotifyService.instance.getRecentlyPlayed();

  @override
  void initState() {
    super.initState();
    tracks = _load();
  }

  void _refresh() => setState(() => tracks = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SpotifyTrack>>(
    future: tracks,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _SpotifyLoadError(error: snapshot.error!, onRetry: _refresh);
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.data!.isEmpty) {
        return Center(
          child: Text(
            widget.saved ? 'Aucun titre aimé.' : 'Aucune écoute récente.',
          ),
        );
      }
      return _SpotifyTrackResults(
        tracks: snapshot.data!,
        isSaved: widget.saved,
        onTrackUnsaved: widget.saved ? _refresh : null,
      );
    },
  );
}

class _SpotifySearchTab extends StatefulWidget {
  const _SpotifySearchTab();

  @override
  State<_SpotifySearchTab> createState() => _SpotifySearchTabState();
}

class _SpotifySearchTabState extends State<_SpotifySearchTab> {
  Future<List<SpotifyTrack>>? results;
  String query = '';

  void _search(String query) {
    if (query.trim().isEmpty) return;
    setState(() {
      this.query = query;
      results = SpotifyService.instance.searchTracks(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: const InputDecoration(
              hintText: 'Rechercher des titres Spotify',
              prefixIcon: Icon(Icons.search),
              filled: true,
            ),
          ),
        ),
        Expanded(
          child: results == null
              ? const Center(
                  child: Text('Saisis un titre, un artiste ou un album.'),
                )
              : FutureBuilder<List<SpotifyTrack>>(
                  future: results,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _SpotifyLoadError(
                        error: snapshot.error!,
                        onRetry: () => _search(query),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.data!.isEmpty) {
                      return const Center(child: Text('Aucun résultat.'));
                    }
                    return _SpotifyTrackResults(tracks: snapshot.data!);
                  },
                ),
        ),
      ],
    );
  }
}

class _SpotifyTrackResults extends StatelessWidget {
  const _SpotifyTrackResults({
    required this.tracks,
    this.isSaved = false,
    this.onTrackUnsaved,
  });

  final List<SpotifyTrack> tracks;
  final bool isSaved;
  final VoidCallback? onTrackUnsaved;

  @override
  Widget build(BuildContext context) => ListView.builder(
    itemCount: tracks.length,
    itemBuilder: (context, index) => _SpotifyTrackRow(
      track: tracks[index],
      isSaved: isSaved,
      onTrackUnsaved: onTrackUnsaved,
    ),
  );
}

class _SpotifyTrackRow extends StatefulWidget {
  const _SpotifyTrackRow({
    required this.track,
    this.isSaved = false,
    this.onTrackUnsaved,
  });

  final SpotifyTrack track;
  final bool isSaved;
  final VoidCallback? onTrackUnsaved;

  @override
  State<_SpotifyTrackRow> createState() => _SpotifyTrackRowState();
}

class _SpotifyTrackRowState extends State<_SpotifyTrackRow> {
  late bool isSaved = widget.isSaved;

  @override
  void didUpdateWidget(covariant _SpotifyTrackRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.isSaved != widget.isSaved) {
      isSaved = widget.isSaved;
    }
  }

  Future<void> _play(BuildContext context) async {
    try {
      await SpotifyService.instance.playTrack(widget.track.uri);
    } on SpotifyException catch (error) {
      if (!context.mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!context.mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!context.mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de contrôler Spotify.',
      );
    }
  }

  Future<void> _open(BuildContext context) async {
    final uri = Uri.https('open.spotify.com', '/track/${widget.track.id}');
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!context.mounted) return;
      if (!launched) {
        _showSpotifyError(
          context,
          'Impossible d’ouvrir le titre dans Spotify.',
        );
      }
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible d’ouvrir Spotify.',
      );
    }
  }

  Future<void> _toggleSaved() async {
    final nextState = !isSaved;
    try {
      await SpotifyService.instance.setTrackSaved(
        widget.track.id,
        saved: nextState,
      );
      if (!mounted) return;
      setState(() => isSaved = nextState);
      if (!nextState) widget.onTrackUnsaved?.call();
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de modifier les titres aimés.',
      );
    }
  }

  Future<void> _addToPlaylist() async {
    try {
      final playlists = await SpotifyService.instance.getPlaylists();
      if (!mounted) return;
      if (playlists.isEmpty) {
        _showSpotifyError(
          context,
          'Crée une playlist Spotify avant d’y ajouter un titre.',
        );
        return;
      }
      final playlist = await showModalBottomSheet<SpotifyPlaylist>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Ajouter à une playlist')),
              ...playlists.map(
                (playlist) => ListTile(
                  leading: _SpotifyArtwork(url: playlist.imageUrl, size: 40),
                  title: Text(playlist.name),
                  onTap: () => Navigator.pop(context, playlist),
                ),
              ),
            ],
          ),
        ),
      );
      if (playlist == null) return;
      await SpotifyService.instance.addTrackToPlaylist(
        playlist.id,
        widget.track.uri,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ajouté à « ${playlist.name} »')));
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible d’ajouter le titre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: _SpotifyArtwork(url: widget.track.imageUrl, size: 48),
    title: Text(
      widget.track.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Text(
      '${widget.track.artist}${widget.track.album.isEmpty ? '' : ' · ${widget.track.album}'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lire sur Spotify Connect',
          onPressed: () => _play(context),
          icon: const Icon(Icons.play_arrow),
        ),
        PopupMenuButton<String>(
          tooltip: 'Options du titre Spotify',
          onSelected: (action) {
            if (action == 'save') _toggleSaved();
            if (action == 'playlist') _addToPlaylist();
            if (action == 'open') _open(context);
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'save',
              child: Text(
                isSaved
                    ? 'Retirer des titres aimés'
                    : 'Ajouter aux titres aimés',
              ),
            ),
            const PopupMenuItem(
              value: 'playlist',
              child: Text('Ajouter à une playlist'),
            ),
            const PopupMenuItem(
              value: 'open',
              child: Text('Ouvrir dans Spotify'),
            ),
          ],
          icon: const Icon(Icons.more_vert),
        ),
      ],
    ),
  );
}

class _SpotifyPlaybackBar extends StatefulWidget {
  const _SpotifyPlaybackBar();

  @override
  State<_SpotifyPlaybackBar> createState() => _SpotifyPlaybackBarState();
}

class _SpotifyPlaybackBarState extends State<_SpotifyPlaybackBar> {
  late Future<SpotifyPlayback?> playback;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    playback = SpotifyService.instance.getPlayback();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _refresh() {
    setState(() => playback = SpotifyService.instance.getPlayback());
  }

  Future<void> _selectDevice() async {
    try {
      final devices = await SpotifyService.instance.getDevices();
      if (!mounted) return;
      if (devices.isEmpty) {
        _showSpotifyError(
          context,
          'Aucun appareil Spotify Connect disponible.',
        );
        return;
      }
      final device = await showModalBottomSheet<SpotifyDevice>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Choisir un appareil Spotify')),
              ...devices.map(
                (device) => ListTile(
                  leading: Icon(
                    device.isActive ? Icons.volume_up : Icons.speaker,
                  ),
                  title: Text(device.name),
                  subtitle: Text(device.type),
                  onTap: () => Navigator.pop(context, device),
                ),
              ),
            ],
          ),
        ),
      );
      if (device == null) return;
      await SpotifyService.instance.transferPlayback(device.id);
      if (!mounted) return;
      _refresh();
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de choisir l’appareil.',
      );
    }
  }

  Future<void> _command(
    Future<void> Function(SpotifyPlayback?) command,
    SpotifyPlayback? current,
  ) async {
    try {
      await command(current);
      if (!mounted) return;
      _refresh();
    } on SpotifyException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on SocketException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on http.ClientException catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de contrôler Spotify.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SpotifyPlayback?>(
    future: playback,
    builder: (context, snapshot) {
      final current = snapshot.data;
      if (snapshot.hasError) {
        return ListTile(
          leading: const Icon(Icons.speaker),
          title: const Text('Spotify Connect'),
          subtitle: Text(snapshot.error.toString()),
          trailing: IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        );
      }
      if (current == null && snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator(minHeight: 2);
      }
      if (current == null) {
        return ListTile(
          leading: const Icon(Icons.speaker),
          title: const Text('Spotify Connect'),
          subtitle: const Text('Ouvre Spotify sur un appareil pour commencer.'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Choisir un appareil',
                onPressed: _selectDevice,
                icon: const Icon(Icons.devices),
              ),
              IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
            ],
          ),
        );
      }
      return Card(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current.track?.name ?? 'Spotify Connect',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      current.track == null
                          ? current.deviceName
                          : '${current.track!.artist} · ${current.deviceName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Titre précédent',
                onPressed: () => _command(
                  (state) => SpotifyService.instance.skipPrevious(),
                  current,
                ),
                icon: const Icon(Icons.skip_previous),
              ),
              IconButton(
                tooltip: current.isPlaying
                    ? 'Pause Spotify'
                    : 'Reprendre Spotify',
                onPressed: () => _command(
                  (state) => state?.isPlaying == true
                      ? SpotifyService.instance.pause()
                      : SpotifyService.instance.resume(),
                  current,
                ),
                icon: Icon(current.isPlaying ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                tooltip: 'Titre suivant',
                onPressed: () => _command(
                  (state) => SpotifyService.instance.skipNext(),
                  current,
                ),
                icon: const Icon(Icons.skip_next),
              ),
              IconButton(
                tooltip: 'Actualiser',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Choisir un appareil',
                onPressed: _selectDevice,
                icon: const Icon(Icons.devices),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SpotifyArtwork extends StatelessWidget {
  const _SpotifyArtwork({required this.url, required this.size});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: url.isEmpty
        ? Container(
            width: size,
            height: size,
            color: const Color(0xFF26262B),
            child: const Icon(Icons.music_note),
          )
        : Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: size,
              height: size,
              color: const Color(0xFF26262B),
              child: const Icon(Icons.music_note),
            ),
          ),
  );
}

class _SpotifyLoadError extends StatelessWidget {
  const _SpotifyLoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline),
          const SizedBox(height: 8),
          Text(error.toString(), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    ),
  );
}

void _showSpotifyError(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _PlaylistPage extends StatefulWidget {
  const _PlaylistPage({
    required this.name,
    required this.trackIds,
    required this.onChanged,
  });

  final String name;
  final List<String> trackIds;
  final Future<void> Function(String name, List<String> trackIds) onChanged;

  @override
  State<_PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<_PlaylistPage> {
  late final List<String> trackIds = List.of(widget.trackIds);

  Future<void> _addTrack() async {
    final available = MediaLibrary.tracks.value
        .where((track) => !trackIds.contains(track.id))
        .toList();
    if (available.isEmpty) return;
    final selectedId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Ajouter un titre'),
        children: available
            .map(
              (track) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, track.id),
                child: Text('${track.title} · ${track.artist}'),
              ),
            )
            .toList(),
      ),
    );
    if (!mounted || selectedId == null) return;
    setState(() => trackIds.add(selectedId));
    await widget.onChanged(widget.name, trackIds);
  }

  Future<void> _removeTrack(String id) async {
    setState(() => trackIds.remove(id));
    await widget.onChanged(widget.name, trackIds);
  }

  Future<void> _reorderTracks(int oldIndex, int newIndex) async {
    setState(() {
      final id = trackIds.removeAt(oldIndex);
      trackIds.insert(newIndex, id);
    });
    await widget.onChanged(widget.name, trackIds);
  }

  @override
  Widget build(BuildContext context) {
    final tracks = trackIds
        .map((id) => MediaLibrary.tracks.value.where((track) => track.id == id))
        .where((matches) => matches.isNotEmpty)
        .map((matches) => matches.first)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: ReorderableListView.builder(
        itemCount: tracks.length,
        itemBuilder: (context, index) {
          final track = tracks[index];
          return ListTile(
            key: ValueKey(track.id),
            leading: TrackArtwork(uri: track.artUrl, width: 48, height: 48),
            title: Text(track.title),
            subtitle: Text(track.artist),
            onTap: () => playTrackQueue(tracks, track),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Lire',
                  onPressed: () => playTrackQueue(tracks, track),
                  icon: const Icon(Icons.play_arrow),
                ),
                IconButton(
                  tooltip: 'Retirer de la playlist',
                  onPressed: () => _removeTrack(track.id),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
          );
        },
        onReorderItem: _reorderTracks,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTrack,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _TrackCollectionPage extends StatelessWidget {
  const _TrackCollectionPage({required this.title, required this.tracks});

  final String title;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView.builder(
        itemCount: tracks.length,
        itemBuilder: (context, index) {
          final track = tracks[index];
          return TrackTile(
            track: track,
            onPlay: () => playTrackQueue(tracks, track),
          );
        },
      ),
    );
  }
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage();
  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  static const _platform = MethodChannel('com.spotiduck.app/settings');
  final TextEditingController _spotifyClientId = TextEditingController();
  int sleepMinutes = 0;
  bool spotifyConnected = false;
  bool spotifyConnecting = false;

  @override
  void initState() {
    super.initState();
    SpotifyService.connectionChanges.addListener(_spotifyConnectionChanged);
    _restoreSpotifyConnection();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        sleepMinutes = prefs.getInt('sleep_minutes') ?? 0;
        _spotifyClientId.text = prefs.getString('spotify_client_id') ?? '';
      });
    });
  }

  Future<void> _restoreSpotifyConnection() async {
    try {
      final connected = await SpotifyService.instance.isConnected();
      SpotifyService.connectionChanges.value = connected;
      if (mounted) setState(() => spotifyConnected = connected);
    } on PlatformException catch (error) {
      if (mounted) {
        _showSpotifyError(
          context,
          error.message ?? 'Impossible de vérifier la session Spotify.',
        );
      }
    } on MissingPluginException catch (error) {
      if (mounted) {
        _showSpotifyError(context, 'Stockage sécurisé indisponible : $error');
      }
    }
  }

  void _spotifyConnectionChanged() {
    if (mounted) {
      setState(() => spotifyConnected = SpotifyService.connectionChanges.value);
    }
  }

  @override
  void dispose() {
    SpotifyService.connectionChanges.removeListener(_spotifyConnectionChanged);
    _spotifyClientId.dispose();
    super.dispose();
  }

  Future<void> _connectSpotify() async {
    final clientId = _spotifyClientId.text.trim();
    if (clientId.isEmpty) {
      _showSpotifyError(
        context,
        'Saisis le Client ID de ton application Spotify.',
      );
      return;
    }
    setState(() => spotifyConnecting = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString('spotify_client_id', clientId)) {
        throw StateError('Le Client ID Spotify n’a pas pu être enregistré.');
      }
      await SpotifyService.instance.connect(clientId);
      if (mounted) {
        setState(() {
          spotifyConnected = true;
          spotifyConnecting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Compte Spotify connecté')),
        );
      }
    } on SpotifyException catch (error) {
      _finishSpotifyConnection(error.message);
    } on SocketException catch (error) {
      _finishSpotifyConnection(error.message);
    } on http.ClientException catch (error) {
      _finishSpotifyConnection(error.message);
    } on FormatException catch (error) {
      _finishSpotifyConnection(error.message);
    } on StateError catch (error) {
      _finishSpotifyConnection(error.message);
    } on PlatformException catch (error) {
      _finishSpotifyConnection(
        error.message ?? 'Échec de la connexion Spotify',
      );
    }
  }

  void _finishSpotifyConnection(String? error) {
    if (!mounted) return;
    setState(() => spotifyConnecting = false);
    if (error != null) _showSpotifyError(context, error);
  }

  Future<void> _disconnectSpotify() async {
    try {
      await SpotifyService.instance.disconnect();
      if (mounted) {
        setState(() => spotifyConnected = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Compte Spotify déconnecté')),
        );
      }
    } on StateError catch (error) {
      if (!mounted) return;
      _showSpotifyError(context, error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showSpotifyError(
        context,
        error.message ?? 'Impossible de supprimer la session Spotify.',
      );
    }
  }

  Future<void> _saveAudioSetting(String key, num value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is int) {
      await prefs.setInt(key, value);
    } else {
      await prefs.setDouble(key, value.toDouble());
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final savedPlaylists = prefs.getString('playlist_data');
    final playlists = savedPlaylists == null
        ? {
            for (final name in prefs.getStringList('playlists') ?? <String>[])
              name: <String>[],
          }
        : jsonDecode(savedPlaylists);
    final backup = jsonEncode({'playlists': playlists});
    final saved = await _platform.invokeMethod<bool>('exportBackup', {
      'json': backup,
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved == true ? 'Sauvegarde exportée' : 'Export annulé',
          ),
        ),
      );
    }
  }

  Future<void> _openBatterySettings(BuildContext context) async {
    try {
      await _platform.invokeMethod('openBatteryOptimization');
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible d’ouvrir les paramètres batterie',
            ),
          ),
        );
      }
    }
  }

  Future<void> importBackup() async {
    try {
      final json = await _platform.invokeMethod<String>('importBackup');
      if (json == null) return;
      final decoded = jsonDecode(json);
      if (decoded is! Map || decoded['playlists'] is! Map) {
        throw const FormatException(
          'Le fichier ne contient pas de playlists SpotiDuck',
        );
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('playlist_data', jsonEncode(decoded['playlists']));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Sauvegarde importée')));
      }
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import invalide : ${error.message}')),
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Échec de l’import')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Paramètres',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: Icon(Icons.battery_saver),
            title: Text('Optimisation batterie'),
            subtitle: Text(
              'Dans Android, choisissez « Non restreint » pour SpotiDuck.',
            ),
            trailing: FilledButton(
              onPressed: () => _openBatterySettings(context),
              child: const Text('Ouvrir'),
            ),
          ),
          const Divider(),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.music_note, color: Color(0xFF1DB954)),
            title: Text('Compte Spotify'),
            subtitle: Text(
              'Playlists, titres aimés, historique, recherche et Spotify Connect.',
            ),
          ),
          TextField(
            controller: _spotifyClientId,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Client ID Spotify',
              hintText: 'À créer dans developer.spotify.com',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'URI de redirection à enregistrer : spotiduck://callback',
            style: TextStyle(fontSize: 12),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'La lecture Spotify passe par Spotify Connect et nécessite '
              'Spotify Premium; SpotiDuck ne télécharge pas les titres.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: spotifyConnecting ? null : _connectSpotify,
                  icon: spotifyConnecting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link),
                  label: Text(
                    spotifyConnecting
                        ? 'Connexion…'
                        : spotifyConnected
                        ? 'Reconnecter Spotify'
                        : 'Connecter Spotify',
                  ),
                ),
              ),
              if (spotifyConnected) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Déconnecter Spotify',
                  onPressed: _disconnectSpotify,
                  icon: const Icon(Icons.link_off),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Exporter les playlists'),
            onTap: () async {
              try {
                await _exportBackup(context);
              } on FormatException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Sauvegarde invalide : ${error.message}'),
                    ),
                  );
                }
              } on PlatformException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(error.message ?? 'Échec de l’export'),
                    ),
                  );
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Importer une sauvegarde'),
            subtitle: const Text(
              'Restaure les playlists depuis un fichier JSON',
            ),
            onTap: importBackup,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.bedtime),
            title: const Text('Minuteur de sommeil'),
            subtitle: Text(
              sleepMinutes == 0 ? 'Désactivé' : '$sleepMinutes minutes',
            ),
            trailing: DropdownButton<int>(
              value: sleepMinutes,
              onChanged: (value) async {
                if (value == null) return;
                setState(() => sleepMinutes = value);
                await _saveAudioSetting('sleep_minutes', value);
                await audioHandler.customAction('sleepTimer', {
                  'minutes': value,
                });
              },
              items: const [
                DropdownMenuItem(value: 0, child: Text('Off')),
                DropdownMenuItem(value: 15, child: Text('15 min')),
                DropdownMenuItem(value: 30, child: Text('30 min')),
                DropdownMenuItem(value: 60, child: Text('60 min')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TrackArtwork extends StatefulWidget {
  const TrackArtwork({
    super.key,
    required this.uri,
    required this.width,
    required this.height,
    this.radius = 8,
  });

  final String uri;
  final double width;
  final double height;
  final double radius;

  @override
  State<TrackArtwork> createState() => _TrackArtworkState();
}

class _TrackArtworkState extends State<TrackArtwork> {
  Future<Uint8List?>? artwork;

  @override
  void initState() {
    super.initState();
    _loadArtwork();
  }

  @override
  void didUpdateWidget(covariant TrackArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uri != widget.uri) _loadArtwork();
  }

  void _loadArtwork() {
    final uri = Uri.tryParse(widget.uri);
    artwork = uri?.scheme == 'content'
        ? MediaLibrary.loadArtwork(widget.uri)
        : null;
  }

  Widget _placeholder() => SizedBox(
    width: widget.width,
    height: widget.height,
    child: const ColoredBox(
      color: Color(0xFF25252A),
      child: Icon(Icons.music_note),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(widget.uri);
    Widget image;
    if (uri == null) {
      image = _placeholder();
    } else if (uri.scheme == 'http' || uri.scheme == 'https') {
      image = Image.network(
        widget.uri,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else if (uri.scheme == 'file') {
      image = Image.file(
        File.fromUri(uri),
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else if (uri.scheme == 'content') {
      image = FutureBuilder<Uint8List?>(
        future: artwork,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null || snapshot.hasError) return _placeholder();
          return Image.memory(
            bytes,
            width: widget.width,
            height: widget.height,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _placeholder(),
          );
        },
      );
    } else {
      image = _placeholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: image,
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({super.key, required this.track, this.onPlay});
  final Track track;
  final Future<void> Function()? onPlay;
  static const _platform = MethodChannel('com.spotiduck.app/settings');

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: TrackArtwork(
        uri: track.artUrl,
        width: 56,
        height: 56,
        radius: 8,
      ),
      title: Text(track.title),
      subtitle: Text('${track.artist} · ${track.album}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!track.isLocal)
            IconButton(
              tooltip: 'Télécharger',
              onPressed: () => _download(context, track),
              icon: const Icon(Icons.download_outlined),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.phone_android, size: 20),
            ),
          IconButton(
            tooltip: 'Lire',
            onPressed: onPlay ?? () => _play(context),
            icon: const Icon(Icons.play_circle_fill),
          ),
        ],
      ),
    );
  }

  Future<void> _play(BuildContext context) async {
    await HapticFeedback.lightImpact();
    try {
      final granted = await _platform.invokeMethod<bool>(
        'requestNotifications',
      );
      if (granted == false && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Autorisez les notifications pour voir les contrôles de lecture.',
            ),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Permission notifications indisponible',
            ),
          ),
        );
      }
    }

    try {
      if (onPlay != null) {
        await onPlay!();
      } else {
        await audioHandler.customAction('playTrack', {'id': track.id});
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message ?? 'Impossible de lire ce titre'),
          ),
        );
      }
    }
  }

  Future<void> _download(BuildContext context, Track track) async {
    final client = http.Client();
    File? temporaryFile;
    File? destinationFile;
    File? previousFile;
    try {
      final response = await client
          .send(http.Request('GET', Uri.parse(track.url)))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != HttpStatus.ok) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Téléchargement impossible (HTTP ${response.statusCode})',
              ),
            ),
          );
        }
        return;
      }
      const maxDownloadBytes = 100 * 1024 * 1024;
      if (response.contentLength != null &&
          response.contentLength! > maxDownloadBytes) {
        throw const FormatException(
          'Le fichier dépasse la limite de téléchargement de 100 Mo.',
        );
      }
      final dir = await getApplicationDocumentsDirectory();
      final destination = File('${dir.path}/offline-${track.id}.mp3');
      destinationFile = destination;
      final temp = File('${destination.path}.part');
      temporaryFile = temp;
      final backup = File('${destination.path}.previous');
      if (await backup.exists()) {
        if (await destination.exists()) {
          await backup.delete();
        } else {
          await backup.rename(destination.path);
        }
      }
      final sink = temp.openWrite();
      var downloadedBytes = 0;
      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 20),
        )) {
          downloadedBytes += chunk.length;
          if (downloadedBytes > maxDownloadBytes) {
            throw const FormatException(
              'Le fichier dépasse la limite de téléchargement de 100 Mo.',
            );
          }
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (await destination.exists()) {
        previousFile = backup;
        await destination.rename(previousFile.path);
      }
      await temp.rename(destination.path);
      if (previousFile != null && await previousFile.exists()) {
        await previousFile.delete();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${track.title} téléchargé')));
      }
    } on http.ClientException catch (error) {
      if (context.mounted) _showDownloadError(context, error.message);
    } on SocketException catch (error) {
      if (context.mounted) _showDownloadError(context, error.message);
    } on FileSystemException catch (error) {
      if (context.mounted) _showDownloadError(context, error.message);
    } on TimeoutException catch (error) {
      if (context.mounted) {
        _showDownloadError(context, error.message ?? 'Délai dépassé');
      }
    } on FormatException catch (error) {
      if (context.mounted) _showDownloadError(context, error.message);
    } finally {
      client.close();
      if (temporaryFile?.existsSync() ?? false) {
        await temporaryFile!.delete();
      }
      if (previousFile != null &&
          destinationFile != null &&
          await previousFile.exists() &&
          !await destinationFile.exists()) {
        await previousFile.rename(destinationFile.path);
      }
    }
  }

  void _showDownloadError(BuildContext context, String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Échec du téléchargement : $message')),
      );
    }
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, mediaSnapshot) {
        final item = mediaSnapshot.data;
        if (item == null) return const SizedBox.shrink();
        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (context, stateSnapshot) {
            final playing = stateSnapshot.data?.playing ?? false;
            final position = stateSnapshot.data?.position ?? Duration.zero;
            final duration = item.duration ?? Duration.zero;
            return Material(
              color: const Color(0xFF1E1E24),
              child: InkWell(
                onTap: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: const Color(0xFF0D0D0F),
                  builder: (_) => FullPlayer(item: item),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LinearProgressIndicator(
                      value: duration.inMilliseconds == 0
                          ? 0
                          : (position.inMilliseconds / duration.inMilliseconds)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                      minHeight: 2,
                      color: const Color(0xFF65D6C4),
                    ),
                    ListTile(
                      leading: TrackArtwork(
                        uri: item.artUri?.toString() ?? '',
                        width: 48,
                        height: 48,
                        radius: 6,
                      ),
                      title: Text(item.title),
                      subtitle: Text(item.artist ?? ''),
                      trailing: IconButton(
                        onPressed: playing
                            ? audioHandler.pause
                            : audioHandler.play,
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _FavoritesPage extends StatefulWidget {
  const _FavoritesPage();

  @override
  State<_FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<_FavoritesPage> {
  late Future<List<String>> favorites;

  @override
  void initState() {
    super.initState();
    favorites = _loadFavorites();
  }

  Future<List<String>> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('favorites') ?? const [];
  }

  void _refresh() => setState(() => favorites = _loadFavorites());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favoris'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: favorites,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Impossible de charger les favoris : ${snapshot.error}',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.isEmpty) {
            return const Center(child: Text('Aucun favori enregistré.'));
          }
          return ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final favoriteIds = snapshot.data!.toSet();
              final savedTracks = tracks
                  .where((track) => favoriteIds.contains(track.id))
                  .toList(growable: false);
              if (savedTracks.isEmpty) {
                return const Center(
                  child: Text('Aucun favori disponible dans la bibliothèque.'),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: savedTracks.length,
                itemBuilder: (context, index) =>
                    TrackTile(track: savedTracks[index]),
              );
            },
          );
        },
      ),
    );
  }
}

class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({required this.item});

  final MediaItem item;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton> {
  bool isFavorite = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favorites = prefs.getStringList('favorites') ?? const [];
      if (mounted) {
        setState(() {
          isFavorite = favorites.contains(widget.item.id);
          loading = false;
        });
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message ?? 'Impossible de charger les favoris.'),
        ),
      );
    }
  }

  Future<void> _toggle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favorites = List<String>.of(
        prefs.getStringList('favorites') ?? const [],
      );
      if (isFavorite) {
        favorites.remove(widget.item.id);
      } else {
        favorites.add(widget.item.id);
      }
      if (!await prefs.setStringList('favorites', favorites)) {
        throw StateError('Les favoris n’ont pas pu être enregistrés.');
      }
      if (!mounted) return;
      setState(() => isFavorite = !isFavorite);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFavorite ? 'Ajouté aux favoris' : 'Retiré des favoris',
          ),
        ),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible d’enregistrer le favori.',
            ),
          ),
        );
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
    onPressed: loading ? null : _toggle,
    icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
  );
}

class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key, required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackState>(
      stream: audioHandler.playbackState,
      builder: (context, snapshot) {
        final state = snapshot.data;
        final playing = state?.playing ?? false;
        final position = state?.position ?? Duration.zero;
        final duration = item.duration ?? const Duration(minutes: 4);
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.92,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                ),
                Expanded(
                  child: TrackArtwork(
                    uri: item.artUri?.toString() ?? '',
                    width: MediaQuery.of(context).size.width - 48,
                    height: MediaQuery.of(context).size.width - 48,
                    radius: 24,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  item.artist ?? '',
                  style: const TextStyle(color: Colors.white70),
                ),
                Slider(
                  value: position.inMilliseconds
                      .clamp(0, duration.inMilliseconds)
                      .toDouble(),
                  max: duration.inMilliseconds == 0
                      ? 1
                      : duration.inMilliseconds.toDouble(),
                  onChanged: (value) =>
                      audioHandler.seek(Duration(milliseconds: value.toInt())),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: 'Aléatoire',
                      onPressed: () =>
                          audioHandler.customAction('toggleShuffle'),
                      icon: const Icon(Icons.shuffle),
                    ),
                    IconButton(
                      onPressed: audioHandler.skipToPrevious,
                      icon: const Icon(Icons.skip_previous, size: 34),
                    ),
                    IconButton(
                      onPressed: playing
                          ? audioHandler.pause
                          : audioHandler.play,
                      icon: Icon(
                        playing
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_filled,
                        size: 72,
                      ),
                    ),
                    IconButton(
                      onPressed: audioHandler.skipToNext,
                      icon: const Icon(Icons.skip_next, size: 34),
                    ),
                    IconButton(
                      tooltip: 'Répéter',
                      onPressed: () =>
                          audioHandler.customAction('toggleRepeat'),
                      icon: const Icon(Icons.repeat),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _FavoriteButton(item: item),
                    IconButton(
                      tooltip: 'File d’attente',
                      onPressed: () {
                        final activeQueue = activeTrackQueue;
                        showModalBottomSheet(
                          context: context,
                          builder: (_) => ListView(
                            shrinkWrap: true,
                            children: activeQueue
                                .map(
                                  (track) => TrackTile(
                                    track: track,
                                    onPlay: () =>
                                        playTrackQueue(activeQueue, track),
                                  ),
                                )
                                .toList(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.queue_music),
                    ),
                    IconButton(
                      tooltip: 'Détails',
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        builder: (_) => Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(item.artist ?? ''),
                              if (item.album != null) Text(item.album!),
                              const SizedBox(height: 16),
                              const Text(
                                'Paroles non disponibles pour ce titre.',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.lyrics_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
