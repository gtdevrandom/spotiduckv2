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
    final pages = const [_HomePage(), _SearchPage(), _LibraryPage(), _SettingsPage()];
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
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
              NavigationDestination(icon: Icon(Icons.search), label: 'Recherche'),
              NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Bibliothèque'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Paramètres'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Bonjour', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 18),
          const Text('À écouter', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ...demoCatalog.map((track) => TrackTile(track: track)),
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

  @override
  Widget build(BuildContext context) {
    final results = demoCatalog.where((track) =>
        '${track.title} ${track.artist}'.toLowerCase().contains(query.toLowerCase()));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            onChanged: (value) => setState(() => query = value),
            decoration: const InputDecoration(
              hintText: 'Titres, artistes, albums',
              prefixIcon: Icon(Icons.search),
              filled: true,
            ),
          ),
          const SizedBox(height: 16),
          ...results.map((track) => TrackTile(track: track)),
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
                const SnackBar(content: Text('Impossible de lire les playlists enregistrées')),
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
              const SnackBar(content: Text('Les données des playlists sont invalides')),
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
    final saved = await prefs.setString('playlist_data', jsonEncode(playlistTracks));
    if (!saved) throw StateError('Les playlists n’ont pas pu être enregistrées');
  }

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouvelle playlist'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Créer')),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _savePlaylist(String name, List<String> trackIds) async {
    setState(() => playlistTracks[name] = List.of(trackIds));
    try {
      await _persistPlaylists();
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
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
          Row(
            children: [
              const Expanded(child: Text('Bibliothèque', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold))),
              IconButton(onPressed: _createPlaylist, icon: const Icon(Icons.add)),
            ],
          ),
          const SizedBox(height: 12),
          ...playlists.map((name) => ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(name),
                subtitle: Text('${playlistTracks[name]?.length ?? 0} titres'),
                trailing: const Icon(Icons.chevron_right),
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
              )),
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
    final available = demoCatalog
        .where((track) => !trackIds.contains(track.id))
        .toList();
    if (available.isEmpty) return;
    final selectedId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Ajouter un titre'),
        children: available
            .map((track) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, track.id),
                  child: Text('${track.title} · ${track.artist}'),
                ))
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
        .map((id) => demoCatalog.where((track) => track.id == id))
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
              leading: const Icon(Icons.music_note),
              title: Text(track.title),
              subtitle: Text(track.artist),
              onTap: () => audioHandler.customAction(
                'playTrack',
                {'id': track.id},
              ),
              trailing: IconButton(
                onPressed: () => _removeTrack(track.id),
                icon: const Icon(Icons.remove_circle_outline),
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

class _SettingsPage extends StatelessWidget {
  const _SettingsPage();
  static const _platform = MethodChannel('com.spotiduck.app/settings');

  Future<void> _exportBackup(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final savedPlaylists = prefs.getString('playlist_data');
    final playlists = savedPlaylists == null
        ? {
            for (final name in prefs.getStringList('playlists') ?? <String>[])
              name: <String>[],
          }
        : jsonDecode(savedPlaylists);
    final backup = jsonEncode({
      'playlists': playlists,
    });
    final saved = await _platform.invokeMethod<bool>(
      'exportBackup',
      {'json': backup},
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saved == true ? 'Sauvegarde exportée' : 'Export annulé'),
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
          SnackBar(content: Text(error.message ?? 'Impossible d’ouvrir les paramètres batterie')),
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
          const Text('Paramètres', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ListTile(
            leading: Icon(Icons.battery_saver),
            title: Text('Optimisation batterie'),
            subtitle: Text('Dans Android, choisissez « Non restreint » pour SpotiDuck.'),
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
                    SnackBar(content: Text('Sauvegarde invalide : ${error.message}')),
                  );
                }
              } on PlatformException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error.message ?? 'Échec de l’export')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({super.key, required this.track});
  final Track track;
  static const _platform = MethodChannel('com.spotiduck.app/settings');

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          track.artUrl,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(
            width: 56,
            height: 56,
            child: ColoredBox(
              color: Color(0xFF25252A),
              child: Icon(Icons.music_note),
            ),
          ),
        ),
      ),
      title: Text(track.title),
      subtitle: Text(track.artist),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Télécharger',
            onPressed: () => _download(context, track),
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: 'Lire',
            onPressed: () => _play(context),
            icon: const Icon(Icons.play_circle_fill),
          ),
        ],
      ),
    );
  }

  Future<void> _play(BuildContext context) async {
    try {
      final granted = await _platform.invokeMethod<bool>('requestNotifications');
      if (granted == false && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Autorisez les notifications pour voir les contrôles de lecture.'),
          ),
        );
      }
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Permission notifications indisponible')),
        );
      }
    }

    try {
      await audioHandler.customAction('playTrack', {'id': track.id});
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Impossible de lire ce titre')),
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
            SnackBar(content: Text('Téléchargement impossible (HTTP ${response.statusCode})')),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${track.title} téléchargé')),
        );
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
                          : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0).toDouble(),
                      minHeight: 2,
                      color: const Color(0xFF65D6C4),
                    ),
                    ListTile(
                      leading: item.artUri == null
                          ? const Icon(Icons.music_note)
                          : ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(item.artUri.toString(), width: 48, height: 48, fit: BoxFit.cover)),
                      title: Text(item.title),
                      subtitle: Text(item.artist ?? ''),
                      trailing: IconButton(
                        onPressed: playing ? audioHandler.pause : audioHandler.play,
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
                  child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.keyboard_arrow_down)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: item.artUri == null
                        ? const ColoredBox(color: Colors.black)
                        : Image.network(item.artUri.toString(), fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(height: 24),
                Text(item.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                Text(item.artist ?? '', style: const TextStyle(color: Colors.white70)),
                Slider(
                  value: position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble(),
                  max: duration.inMilliseconds == 0 ? 1 : duration.inMilliseconds.toDouble(),
                  onChanged: (value) => audioHandler.seek(Duration(milliseconds: value.toInt())),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(onPressed: audioHandler.skipToPrevious, icon: const Icon(Icons.skip_previous, size: 34)),
                    IconButton(
                      onPressed: playing ? audioHandler.pause : audioHandler.play,
                      icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_filled, size: 72),
                    ),
                    IconButton(onPressed: audioHandler.skipToNext, icon: const Icon(Icons.skip_next, size: 34)),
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
