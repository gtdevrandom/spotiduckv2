import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_handler.dart';
import 'catalog.dart';
import 'media_library.dart';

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
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Bonjour',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final localCount = tracks.where((track) => track.isLocal).length;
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
                    onSelected: (_) => setState(() => selectedFilter = filter),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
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
                return Column(
                  children: groups.entries
                      .map(
                        (entry) => ListTile(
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
                        ),
                      )
                      .toList(),
                );
              }
              final visibleTracks = selectedFilter == 'Titres'
                  ? tracks.where((track) => track.isLocal)
                  : tracks;
              return Column(
                children: visibleTracks
                    .map((track) => TrackTile(track: track))
                    .toList(),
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
      child: ListView(
        padding: const EdgeInsets.all(16),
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
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final normalizedQuery = query.toLowerCase();
              final results = tracks.where(
                (track) => '${track.title} ${track.artist} ${track.album}'
                    .toLowerCase()
                    .contains(normalizedQuery),
              );
              return Column(
                children: results
                    .map((track) => TrackTile(track: track))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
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
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle playlist'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    controller.dispose();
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
    final controller = TextEditingController(text: name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renommer la playlist'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Renommer'),
          ),
        ],
      ),
    );
    controller.dispose();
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
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Bibliothèque',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: _createPlaylist,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<List<Track>>(
            valueListenable: MediaLibrary.tracks,
            builder: (context, tracks, _) {
              final albums = <String, List<Track>>{};
              for (final track in tracks) {
                if (track.isLocal) {
                  albums.putIfAbsent(track.album, () => []).add(track);
                }
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (albums.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Albums sur cet appareil',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ...albums.entries.map(
                    (entry) => ListTile(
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
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          ...playlists.map(
            (name) => ListTile(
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
            ),
          ),
        ],
      ),
    );
  }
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
      body: ReorderableListView(
        onReorderItem: _reorderTracks,
        children: [
          for (final track in tracks)
            ListTile(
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
            ),
        ],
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
      body: ListView(
        children: tracks
            .map(
              (track) => TrackTile(
                track: track,
                onPlay: () => playTrackQueue(tracks, track),
              ),
            )
            .toList(),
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
  double quality = 2;
  double crossfade = 0;
  int sleepMinutes = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        quality = prefs.getDouble('audio_quality') ?? 2;
        crossfade = prefs.getDouble('crossfade_seconds') ?? 0;
        sleepMinutes = prefs.getInt('sleep_minutes') ?? 0;
      });
    });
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
            leading: const Icon(Icons.graphic_eq),
            title: const Text('Qualité audio'),
            subtitle: const Text(
              'Préférence enregistrée pour les sources compatibles',
            ),
            trailing: DropdownButton<double>(
              value: quality,
              onChanged: (value) async {
                if (value == null) return;
                setState(() => quality = value);
                await _saveAudioSetting('audio_quality', value);
              },
              items: const [
                DropdownMenuItem(value: 1, child: Text('Éco')),
                DropdownMenuItem(value: 2, child: Text('Standard')),
                DropdownMenuItem(value: 3, child: Text('Élevée')),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.blur_on),
            title: const Text('Fondu enchaîné'),
            subtitle: Text(
              crossfade == 0 ? 'Désactivé' : '${crossfade.round()} secondes',
            ),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: crossfade,
                max: 12,
                divisions: 12,
                label: crossfade == 0 ? 'Off' : '${crossfade.round()} s',
                onChanged: (value) => setState(() => crossfade = value),
                onChangeEnd: (value) =>
                    _saveAudioSetting('crossfade_seconds', value),
              ),
            ),
          ),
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
      final dir = await getApplicationDocumentsDirectory();
      final destination = File('${dir.path}/offline-${track.id}.mp3');
      final temp = File('${destination.path}.part');
      temporaryFile = temp;
      final sink = temp.openWrite();
      try {
        await response.stream.forEach(sink.add);
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (destination.existsSync()) await destination.delete();
      await temp.rename(destination.path);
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
    } finally {
      client.close();
      if (temporaryFile?.existsSync() ?? false) {
        await temporaryFile!.delete();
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
                    IconButton(
                      tooltip: 'Favori',
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        final favorites =
                            prefs.getStringList('favorites') ?? const [];
                        final updated = List<String>.of(favorites);
                        if (updated.contains(item.id)) {
                          updated.remove(item.id);
                        } else {
                          updated.add(item.id);
                        }
                        await prefs.setStringList('favorites', updated);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                updated.contains(item.id)
                                    ? 'Ajouté aux favoris'
                                    : 'Retiré des favoris',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.favorite_border),
                    ),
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
