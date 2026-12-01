import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const crimson = Color(0xFFE50935);
const background = Color(0xFF09090C);
const panel = Color(0xFF17171D);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final handler = await AudioService.init(
    builder: MusicAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.carter.music.audio',
      androidNotificationChannelName: 'CART3R MUSIC',
      androidNotificationOngoing: true,
    ),
  );
  runApp(Cart3rMusicApp(handler: handler as MusicAudioHandler));
}

class MusicAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;

  MusicAudioHandler() {
    _stateSub = player.playerStateStream.listen((_) => _publishState());
    _positionSub = player.positionStream.listen((_) => _publishState());
  }

  void _publishState() {
    final state = player.playerState;
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        state.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: switch (state.processingState) {
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
        ProcessingState.idle => AudioProcessingState.idle,
      },
      playing: state.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: player.currentIndex,
    ));
  }

  Future<void> playFile(MediaItem item) async {
    mediaItem.add(item);
    await player.setAudioSource(AudioSource.uri(Uri.file(item.id), tag: item));
    await player.play();
  }

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> skipToNext() async {
    if (player.hasNext) await player.seekToNext();
  }
  @override
  Future<void> skipToPrevious() async {
    if (player.hasPrevious) await player.seekToPrevious();
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _positionSub?.cancel();
    await player.dispose();
  }
}

class Cart3rMusicApp extends StatelessWidget {
  const Cart3rMusicApp({super.key, required this.handler});
  final MusicAudioHandler handler;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'CART3R MUSIC',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(primary: crimson, surface: panel),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(backgroundColor: background, foregroundColor: Colors.white),
    ),
    home: LibraryScreen(handler: handler),
  );
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.handler});
  final MusicAudioHandler handler;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<String> tracks = [];
  Set<String> favourites = {};
  String search = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  Future<void> _loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      tracks = prefs.getStringList('tracks') ?? [];
      favourites = (prefs.getStringList('favourites') ?? []).toSet();
      loading = false;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('tracks', tracks);
    await prefs.setStringList('favourites', favourites.toList());
  }

  Future<void> _importMusic() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
    if (result == null) return;
    final directory = await getApplicationDocumentsDirectory();
    final musicDirectory = Directory('${directory.path}/Music');
    await musicDirectory.create(recursive: true);
    var added = 0;
    for (final file in result.files) {
      final sourcePath = file.path;
      if (sourcePath == null) continue;
      final extension = file.extension ?? 'audio';
      final safeName = '${DateTime.now().microsecondsSinceEpoch}_${file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
      final destination = await File(sourcePath).copy('${musicDirectory.path}/$safeName');
      if (!tracks.contains(destination.path)) {
        tracks.add(destination.path);
        added++;
      }
    }
    await _save();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added == 0 ? 'No new tracks imported' : 'Imported $added track(s)')));
    }
  }

  String _title(String path) {
    final name = path.split(Platform.pathSeparator).last;
    return name.replaceFirst(RegExp(r'^\d+_'), '').replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll('_', ' ');
  }

  Future<void> _play(String path) async {
    final title = _title(path);
    await widget.handler.playFile(MediaItem(
      id: path,
      album: 'CART3R MUSIC',
      title: title,
      artist: 'Unknown artist',
    ));
  }

  Future<void> _toggleFavourite(String path) async {
    setState(() {
      if (!favourites.add(path)) favourites.remove(path);
    });
    await _save();
  }

  Future<void> _delete(String path) async {
    await widget.handler.player.stop();
    try { await File(path).delete(); } catch (_) {}
    tracks.remove(path);
    favourites.remove(path);
    await _save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final visible = tracks.where((p) => _title(p).toLowerCase().contains(search.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('CART3R MUSIC', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)),
        actions: [IconButton(onPressed: _importMusic, icon: const Icon(Icons.add_rounded), tooltip: 'Import music')],
      ),
      body: loading ? const Center(child: CircularProgressIndicator(color: crimson)) : Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 18),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF310817), Color(0xFF17171D)]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: crimson.withOpacity(.35)),
            ),
            child: Row(children: [
              const Icon(Icons.graphic_eq, color: crimson, size: 38),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('YOUR MUSIC. OFFLINE.', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 4),
                Text('${tracks.length} tracks stored on this iPhone', style: const TextStyle(color: Colors.white70)),
              ])),
              IconButton(onPressed: _importMusic, icon: const Icon(Icons.file_upload_outlined, color: crimson, size: 28)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (value) => setState(() => search = value),
              decoration: InputDecoration(
                hintText: 'Search your library',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: panel,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(child: visible.isEmpty
            ? Center(child: Text(tracks.isEmpty ? 'Import music to get started' : 'No matching tracks', style: const TextStyle(color: Colors.white54)))
            : ListView.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final path = visible[index];
                  final title = _title(path);
                  final isFavourite = favourites.contains(path);
                  return ListTile(
                    leading: Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(color: const Color(0xFF28101A), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.music_note, color: crimson),
                    ),
                    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: const Text('Stored offline', style: TextStyle(color: Colors.white54)),
                    onTap: () => _play(path),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'fav') _toggleFavourite(path);
                        if (value == 'delete') _delete(path);
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'fav', child: Text(isFavourite ? 'Remove favourite' : 'Add favourite')),
                        const PopupMenuItem(value: 'delete', child: Text('Delete track')),
                      ],
                      icon: Icon(isFavourite ? Icons.favorite : Icons.more_vert, color: isFavourite ? crimson : Colors.white70),
                    ),
                  );
                },
              )),
          _NowPlayingBar(handler: widget.handler),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        onPressed: _importMusic,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _NowPlayingBar extends StatelessWidget {
  const _NowPlayingBar({required this.handler});
  final MusicAudioHandler handler;

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: handler.mediaItem,
    builder: (context, snapshot) {
      final item = snapshot.data;
      if (item == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: crimson.withOpacity(.4))),
        child: Row(children: [
          const Icon(Icons.album, color: crimson, size: 30),
          const SizedBox(width: 10),
          Expanded(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton(onPressed: handler.skipToPrevious, icon: const Icon(Icons.skip_previous)),
          StreamBuilder<PlaybackState>(
            stream: handler.playbackState,
            builder: (context, state) => IconButton(
              onPressed: state.data?.playing == true ? handler.pause : handler.play,
              icon: Icon(state.data?.playing == true ? Icons.pause_circle_filled : Icons.play_circle_fill, color: crimson, size: 34),
            ),
          ),
          IconButton(onPressed: handler.skipToNext, icon: const Icon(Icons.skip_next)),
        ]),
      );
    },
  );
}
