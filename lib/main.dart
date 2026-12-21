import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'cast.dart';
import 'common.dart';
import 'discord.dart';
import 'now_playing.dart';

// Discord Developer Portal -> New Application "GoonBar200" -> Application ID
const discordAppId = 'YOUR_DISCORD_APP_ID';


const memes = [
  'sigma grindset activated 🗿',
  'no cap, this slaps',
  'skibidi vibes only',
  'bro is cooking 🔥',
  'certified hood classic',
  'ear. gasm.',
  'rizz level: 200',
  'W track, L neighbors',
  'this one hits different fr',
  'bass so heavy it needs a license',
  'mom said it is my turn to pick the music',
  'NPC could never',
  'volume at 100, brain at 0',
  'just one more song (it is 4 AM)',
  'aura +1000',
  'goated with the sauce',
];

const taglines = [
  'music, but make it sigma',
  'your ears called, they said thanks',
  'now with 200% more memes',
  'no ads, only vibes',
  'built different',
];

const emptyLib = [
  'Nothing here. Even the NPCs have more songs 💀',
  'Your library is emptier than my wallet',
  'Add some music, bro. Don\'t be shy 🗿',
];

final rnd = Random();
String pick(List<String> l) => l[rnd.nextInt(l.length)];
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLook();
  if (Platform.isWindows) {
    JustAudioMediaKit.ensureInitialized();
    await Discord.init(discordAppId);
  }
  runApp(const GoonBarApp());
}

class GoonBarApp extends StatelessWidget {
  const GoonBarApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([accentN, bgN]),
        builder: (_, __) => MaterialApp(
        title: 'GoonBar200',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: ColorScheme.fromSeed(
            seedColor: accent,
            brightness: Brightness.dark,
          ).copyWith(primary: accent, surface: bg),
          sliderTheme: const SliderThemeData(
            trackHeight: 3,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
          ),
        ),
        home: Home(),
      ));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final player = AudioPlayer();
  List<String> library = [];
  Map<String, List<String>> playlists = {};
  List<String> queue = [];
  int idx = -1;
  int tab = 0;
  bool playing = false;
  Duration pos = Duration.zero, dur = Duration.zero;
  String meme = memes[0];
  final tagline = pick(taglines);
  bool rx = false;

  @override
  void initState() {
    super.initState();
    _load();
    player.positionStream.listen((d) => setState(() => pos = d));
    player.durationStream.listen((d) {
      setState(() => dur = d ?? Duration.zero);
      if (playing) _rpc();
    });
    player.currentIndexStream.listen((i) {
      setState(() {
        idx = i ?? -1;
        meme = pick(memes);
      });
      _rpc();
    });
    player.playerStateStream.listen((s) {
      if (s.playing != playing) {
        setState(() => playing = s.playing);
        _rpc();
      }
    });
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final lib = List<String>.from(jsonDecode(sp.getString('lib') ?? '[]'));
    final pl = (jsonDecode(sp.getString('pl') ?? '{}') as Map)
        .map((k, v) => MapEntry(k as String, List<String>.from(v)));
    meta = (jsonDecode(sp.getString('meta') ?? '{}') as Map)
        .map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
    rx = sp.getBool('rx') ?? false;
    setState(() {
      library = lib.where((f) => File(f).existsSync()).toList();
      playlists = pl;
    });
    if (rx) _startRx();
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('lib', jsonEncode(library));
    await sp.setString('pl', jsonEncode(playlists));
    await sp.setString('meta', jsonEncode({for (final e in meta.entries) if (!e.key.startsWith('http')) e.key: e.value}));
  }

  // Discord Rich Presence (Windows). Start/end timestamps = time bar in Discord.
  void _rpc() {
    if (!Platform.isWindows) return;
    if (idx < 0 || idx >= queue.length || !playing || dur == Duration.zero) {
      Discord.clear();
      return;
    }
    final start = DateTime.now().millisecondsSinceEpoch - pos.inMilliseconds;
    Discord.set(artistOf(queue[idx]).isEmpty ? title(queue[idx]) : '${title(queue[idx])} — ${artistOf(queue[idx])}', start, start + dur.inMilliseconds);
  }

  void _openNow() => Navigator.of(context).push(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => NowPlaying(player: player, queue: () => queue, onCast: () => _castTo(queue[idx])),
        transitionsBuilder: (_, a, __, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ));

  Future<void> _toggleRx() async {
    rx = !rx;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('rx', rx);
    if (rx) {
      await _startRx();
      _toast('TV mode ON. Waiting for a phone 📺');
    } else {
      await Cast.stopReceiver();
      _toast('TV mode off');
    }
    setState(() {});
  }

  Future<void> _startRx() async {
    try {
      await Cast.startReceiver(Platform.localHostname, (url, t, a) {
        meta[url] = {'title': t, 'artist': a};
        _play([url], 0);
      });
    } catch (_) {
      _toast('Could not start TV mode');
    }
  }

  Future<void> _editInfo(String path) async {
    final m = Map<String, String>.from(meta[path] ?? {});
    final c = TextEditingController(text: m['artist'] ?? '');
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (_, set) => AlertDialog(
          title: Text(title(path), maxLines: 1, overflow: TextOverflow.ellipsis),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: c, decoration: const InputDecoration(hintText: 'Artist')),
            const SizedBox(height: 12),
            coverBox(path, 90, false, cover: m['cover']),
            TextButton(
              onPressed: () async {
                final r = await FilePicker.platform.pickFiles(type: FileType.image);
                final f = r?.files.single.path;
                if (f != null) set(() => m['cover'] = f);
              },
              child: const Text('Pick cover'),
            ),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      ),
    );
    m['artist'] = c.text.trim();
    setState(() => meta[path] = m);
    await _save();
  }

  Future<void> _castTo(String path) async {
    _toast('Looking for TVs on your Wi-Fi…');
    final devs = await Cast.discover();
    if (!mounted) return;
    if (devs.isEmpty) {
      _toast('No TVs found. Turn on TV mode on the TV (cast icon) 🗿');
      return;
    }
    final ip = devs.length == 1
        ? devs.keys.first
        : await showDialog<String>(
            context: context,
            builder: (_) => SimpleDialog(title: const Text('Cast to'), children: [
              for (final e in devs.entries) SimpleDialogOption(onPressed: () => Navigator.pop(context, e.key), child: Text(e.value)),
            ]),
          );
    if (ip == null) return;
    await Cast.send(ip, path, title(path), artistOf(path));
    player.pause();
    _toast('Sent to ${devs[ip]} 📺 ${pick(memes)}');
  }

  void _look() => showModalBottomSheet(
        context: context,
        backgroundColor: bar,
        showDragHandle: true,
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([accentN, bgN, playerN]),
          builder: (_, __) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Accent color', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final c in accents)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      accentN.value = Color(c);
                      saveLook();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: accent.toARGB32() == c ? Colors.white : Colors.transparent, width: 3),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 20),
              const Text('Background', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (var i = 0; i < bgs.length; i++)
                  ChoiceChip(
                    label: Text(bgs[i].$1),
                    selected: bgN.value == i,
                    onSelected: (_) {
                      bgN.value = i;
                      saveLook();
                    },
                  ),
              ]),
              const SizedBox(height: 20),
              const Text('Player style', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final e in ['Vinyl', 'Card'].indexed)
                  ChoiceChip(
                    label: Text(e.$2),
                    selected: playerN.value == e.$1,
                    onSelected: (_) {
                      playerN.value = e.$1;
                      saveLook();
                    },
                  ),
              ]),
            ]),
          ),
        ),
      );

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
  }

  Future<void> _addMusic() async {
    final res = await FilePicker.platform
        .pickFiles(type: FileType.audio, allowMultiple: true);
    if (res == null) return;
    final paths = res.paths.whereType<String>().where((x) => !library.contains(x));
    setState(() => library.addAll(paths));
    await _save();
    _toast('+${paths.length} tracks. ${pick(memes)}');
  }

  Future<void> _play(List<String> list, int i) async {
    queue = List.of(list);
    await player.setAudioSource(
      ConcatenatingAudioSource(children: [for (final f in queue) f.startsWith('http') ? AudioSource.uri(Uri.parse(f)) : AudioSource.file(f)]),
      initialIndex: i,
    );
    player.play();
  }

  Future<String?> _ask(String hint) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _newPlaylist() async {
    final n = await _ask('Playlist name (make it fire)');
    if (n == null || n.isEmpty) return;
    setState(() => playlists[n] = []);
    await _save();
  }

  Future<void> _addToPlaylist(String path) async {
    if (playlists.isEmpty) {
      _toast('Make a playlist first, chief 🗿');
      return;
    }
    final n = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Add to playlist'),
        children: [
          for (final k in playlists.keys)
            SimpleDialogOption(onPressed: () => Navigator.pop(context, k), child: Text(k)),
        ],
      ),
    );
    if (n == null) return;
    setState(() => playlists[n]!.add(path));
    await _save();
    _toast('Added to $n. ${pick(memes)}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          _header(),
          Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(tab), child: tab == 0 ? _libraryView() : _playlistsView()))),
          _playerBar(),
        ]),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('GoonBar', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            Text('200', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: accent)),
            const Spacer(),
            IconButton(onPressed: _toggleRx, tooltip: 'TV mode', icon: Icon(Icons.cast_connected_rounded, color: rx ? accent : Colors.white54)),
            IconButton(onPressed: _look, tooltip: 'Appearance', icon: const Icon(Icons.palette_outlined)),
            IconButton(
              onPressed: tab == 0 ? _addMusic : _newPlaylist,
              icon: Icon(tab == 0 ? Icons.add_rounded : Icons.playlist_add_rounded),
            ),
          ]),
          Text(tagline, style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 12),
          Row(children: [
            for (final (i, t) in ['Library', 'Playlists'].indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(t),
                  selected: tab == i,
                  onSelected: (_) => setState(() => tab = i),
                ),
              ),
          ]),
        ]),
      );

  Widget _libraryView() {
    if (library.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(pick(emptyLib), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 16)),
        ),
      );
    }
    return ListView.builder(
      itemCount: library.length,
      itemBuilder: (_, i) => _trackTile(library[i], () => _play(library, i), onRemove: () async {
        setState(() => library.removeAt(i));
        await _save();
      }),
    );
  }

  Widget _trackTile(String path, VoidCallback onTap, {VoidCallback? onRemove}) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c)),
        child: _tile(path, onTap, onRemove: onRemove),
      );

  Widget _tile(String path, VoidCallback onTap, {VoidCallback? onRemove}) {
    final current = idx >= 0 && idx < queue.length && queue[idx] == path;
    return ListTile(
      leading: coverBox(path, 44, current),
      title: Text(title(path), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: current ? accent : null)),
      subtitle: artistOf(path).isEmpty ? null : Text(artistOf(path), maxLines: 1, style: const TextStyle(color: Colors.white38)),
      onTap: onTap,
      trailing: PopupMenuButton<String>(
        onSelected: (v) => v == 'pl' ? _addToPlaylist(path) : v == 'info' ? _editInfo(path) : v == 'cast' ? _castTo(path) : onRemove?.call(),
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'pl', child: Text('Add to playlist')),
          const PopupMenuItem(value: 'info', child: Text('Artist & cover')),
          const PopupMenuItem(value: 'cast', child: Text('Cast to TV')),
          if (onRemove != null) const PopupMenuItem(value: 'rm', child: Text('Remove')),
        ],
      ),
    );
  }

  Widget _playlistsView() {
    if (playlists.isEmpty) {
      return const Center(child: Text('No playlists yet. Tap the button, be a legend 🗿', style: TextStyle(color: Colors.white54)));
    }
    return ListView(children: [
      for (final e in playlists.entries)
        ExpansionTile(
          title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${e.value.length} tracks', style: const TextStyle(color: Colors.white38)),
          leading: IconButton(
            icon: Icon(Icons.play_circle_fill_rounded, color: accent),
            onPressed: e.value.isEmpty ? null : () => _play(e.value, 0),
          ),
          children: [
            for (final (i, f) in e.value.indexed)
              _trackTile(f, () => _play(e.value, i), onRemove: () async {
                setState(() => e.value.removeAt(i));
                await _save();
              }),
            TextButton(
              onPressed: () async {
                setState(() => playlists.remove(e.key));
                await _save();
                _toast('Playlist deleted. F in the chat 🫡');
              },
              child: const Text('Delete playlist'),
            ),
          ],
        ),
    ]);
  }

  Widget _playerBar() {
    final has = idx >= 0 && idx < queue.length;
    final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final val = pos.inMilliseconds.clamp(0, max.toInt()).toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: bar,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextButton(
            onPressed: has ? _openNow : null,
            child: Text(has ? title(queue[idx]) : 'Nothing playing',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        Text(has ? meme : 'Silence is not sigma', style: const TextStyle(color: Colors.white38, fontSize: 12)),
        Row(children: [
          Text(fmt(pos), style: const TextStyle(fontSize: 12, color: Colors.white54)),
          Expanded(
            child: Slider(
              value: val,
              max: max,
              onChanged: has ? (v) => setState(() => pos = Duration(milliseconds: v.toInt())) : null,
              onChangeEnd: (v) async {
                await player.seek(Duration(milliseconds: v.toInt()));
                _rpc();
              },
            ),
          ),
          Text(fmt(dur), style: const TextStyle(fontSize: 12, color: Colors.white54)),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(iconSize: 30, onPressed: has ? player.seekToPrevious : null, icon: const Icon(Icons.skip_previous_rounded)),
          const SizedBox(width: 8),
          IconButton.filled(
            iconSize: 34,
            style: IconButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
            onPressed: has ? () => playing ? player.pause() : player.play() : null,
            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
          ),
          const SizedBox(width: 8),
          IconButton(iconSize: 30, onPressed: has ? player.seekToNext : null, icon: const Icon(Icons.skip_next_rounded)),
        ]),
      ]),
    );
  }
}
