class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.url,
    required this.artUrl,
    this.isLocal = false,
    this.durationMs,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String url;
  final String artUrl;
  final bool isLocal;
  final int? durationMs;
}

const demoCatalog = [
  Track(
    id: '1',
    title: 'Midnight Drive',
    artist: 'Luna Bay',
    album: 'Neon Coast',
    url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3',
    artUrl: 'https://picsum.photos/seed/midnight/600',
  ),
  Track(
    id: '2',
    title: 'Afterglow',
    artist: 'North Current',
    album: 'Slow Horizon',
    url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3',
    artUrl: 'https://picsum.photos/seed/afterglow/600',
  ),
  Track(
    id: '3',
    title: 'Blue Static',
    artist: 'Milo June',
    album: 'Signals',
    url: 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3',
    artUrl: 'https://picsum.photos/seed/blue-static/600',
  ),
];
