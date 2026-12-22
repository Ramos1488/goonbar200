import 'dart:async';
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
import 'devices.dart';
import 'discord.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'desktop.dart';
import 'lyrics.dart';
import 'now_playing.dart';
import 'package:path_provider/path_provider.dart';
import 'tags.dart';
import 'update.dart';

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
  docsDir = (await getApplicationSupportDirectory()).path;
  if (Platform.isAndroid) {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.example.goonbar200.audio',
      androidNotificationChannelName: 'GoonBar200',
      androidNotificationOngoing: true,
    );
  }
  if (Platform.isWindows) {
    JustAudioMediaKit.ensureInitialized();
    await Desktop.preInit();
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
  late final player = AudioPlayer(audioPipeline: Platform.isAndroid ? AudioPipeline(androidAudioEffects: [eqFx, loudFx]) : null);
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
  String? rxIp;
  String query = '';
  int sortMode = 0;
  bool mini = false;
  int listenSec = 0, plays = 0;
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _startTickers();
    player.positionStream.listen((d) => setState(() => pos = d));
    player.durationStream.listen((d) {
      setState(() => dur = d ?? Duration.zero);
      if (playing) _rpc();
    });
    player.currentIndexStream.listen((i) {
      setState(() {
        idx = i ?? -1;
        if (i != null) plays++;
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
    ticker?.cancel();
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
    relayHost = sp.getString('relay');
    fav = Set<String>.from(jsonDecode(sp.getString('fav') ?? '[]'));
    listenSec = sp.getInt('sec') ?? 0;
    plays = sp.getInt('plays') ?? 0;
    setState(() {
      library = lib.where((f) => File(f).existsSync()).toList();
      playlists = pl;
    });
    if (rx) _startRx();
    _scanTags();
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('lib', jsonEncode(library));
    await sp.setString('pl', jsonEncode(playlists));
    await sp.setString('meta', jsonEncode({for (final e in meta.entries) if (!e.key.startsWith('http')) e.key: e.value}));
    await sp.setString('fav', jsonEncode(fav.toList()));
  }

  // Discord Rich Presence (Windows). Start/end timestamps = time bar in Discord.
  void _rpc() {
    final ok = idx >= 0 && idx < queue.length && playing && dur != Duration.zero;
    final f = ok ? queue[idx] : '';
    final t = !ok ? '' : artistOf(f).isEmpty ? title(f) : '${title(f)} — ${artistOf(f)}';
    if (Platform.isWindows) {
      if (!ok) {
        Discord.clear();
      } else {
        final start = DateTime.now().millisecondsSinceEpoch - pos.inMilliseconds;
        Discord.set(t, start, start + dur.inMilliseconds);
      }
    } else if (relayHost != null) {
      Cast.fire(relayHost!, ok ? {'cmd': 'presence', 'title': t, 'pos': pos.inMilliseconds, 'dur': dur.inMilliseconds} : {'cmd': 'presence_off'});
    }
  }

  void _startTickers() {
    ticker = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!playing) return;
      listenSec += 10;
      if (listenSec % 3600 == 0) _toast('Achievement: ${listenSec ~/ 3600}h of music. ${pick(memes)} 🏆');
      final sp = await SharedPreferences.getInstance();
      await sp.setInt('sec', listenSec);
      await sp.setInt('plays', plays);
    });
    Timer.periodic(const Duration(seconds: 4), (_) {
      for (final ip in syncPeers) {
        Cast.fire(ip, {'cmd': 'sync', 'idx': player.currentIndex ?? 0, 'pos': player.position.inMilliseconds, 'playing': player.playing});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkUpdate(context);
    });
    if (Platform.isWindows) {
      Desktop.init(toggle: () => playing ? player.pause() : player.play(), next: player.seekToNext, prev: player.seekToPrevious);
    }
  }

  Future<void> _scanTags() async {
    var changed = false;
    for (final f in List.of(library)) {
      if (meta[f] == null) {
        await readTags(f);
        changed = true;
      }
    }
    if (changed) {
      await _save();
      if (mounted) setState(() {});
    }
  }

  void _toggleMini() {
    setState(() => mini = !mini);
    Desktop.setMini(mini);
  }

  void _menu(String v, String path, VoidCallback? onRemove) {
    switch (v) {
      case 'pl':
        _addToPlaylist(path);
      case 'info':
        _editInfo(path);
      case 'cast':
        _castTo(path);
      case 'lyrics':
        _pickLyrics(path);
      case 'fav':
        setState(() => fav.contains(path) ? fav.remove(path) : fav.add(path));
        _save();
      default:
        onRemove?.call();
    }
  }

  Future<void> _pickLyrics(String path) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['lrc', 'txt']);
    final src = r?.files.single.path;
    if (src == null || docsDir == null) return;
    final dst = '$docsDir/lyrics/${path.hashCode.toRadixString(36)}.lrc';
    await File(dst).create(recursive: true);
    await File(src).copy(dst);
    meta[path] = {...?meta[path], 'lrc': dst};
    dropLyricsCache(path);
    await _save();
    _toast('Lyrics attached 🎤');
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
      await Cast.startReceiver(Platform.localHostname, _onCmd);
      rxIp = await Cast.localIp();
      if (mounted) setState(() {});
    } catch (_) {
      _toast('Could not start TV mode');
    }
  }

  Future<void> _editInfo(String path) async {
    final m = Map<String, String>.from(meta[path] ?? {});
    final c = TextEditingController(text: m['artist'] ?? '');
    final t = TextEditingController(text: title(path));
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (_, set) => AlertDialog(
          title: Text(title(path), maxLines: 1, overflow: TextOverflow.ellipsis),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: t, decoration: const InputDecoration(hintText: 'Title')),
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
    m['title'] = t.text.trim();
    if (m['title']!.isEmpty) m.remove('title');
    setState(() => meta[path] = m);
    await _save();
  }

  Future<void> _castTo(String _) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: bar,
        showDragHandle: true,
        builder: (_) => DevicesSheet(player: player, queue: () => queue, onRelay: _saveRelay),
      );

  Future<void> _saveRelay() async {
    final sp = await SharedPreferences.getInstance();
    relayHost == null ? await sp.remove('relay') : await sp.setString('relay', relayHost!);
  }

  Future<Map<String, dynamic>> _onCmd(Map<String, dynamic> c) async {
    switch (c['cmd']) {
      case 'play':
        {
          final items = (c['items'] as List).cast<Map>();
          for (final it in items) {
            meta[it['url'] as String] = {'title': '${it['title']}', 'artist': '${it['artist']}'};
          }
          await _play([for (final it in items) it['url'] as String], (c['index'] as int?) ?? 0);
          if (c['loop'] != null) player.setLoopMode(LoopMode.values[c['loop'] as int]);
          if (c['shuffle'] != null) player.setShuffleModeEnabled(c['shuffle'] == true);
          final p0 = (c['pos'] as int?) ?? 0;
          if (p0 > 0) player.seek(Duration(milliseconds: p0));
        }
      case 'pause':
        player.pause();
      case 'resume':
        player.play();
      case 'seek':
        player.seek(Duration(milliseconds: c['ms'] as int));
      case 'volume':
        player.setVolume((c['v'] as num).toDouble());
      case 'next':
        player.seekToNext();
      case 'prev':
        player.seekToPrevious();
      case 'loop':
        player.setLoopMode(LoopMode.values[c['v'] as int]);
      case 'shuffle':
        player.setShuffleModeEnabled(c['v'] == true);
      case 'presence':
        {
          final st0 = DateTime.now().millisecondsSinceEpoch - (c['pos'] as int);
          Discord.set(c['title'] as String, st0, st0 + (c['dur'] as int));
        }
      case 'sync':
        {
          final i = c['idx'] as int, p0 = c['pos'] as int;
          if (player.currentIndex != i) {
            await player.seek(Duration(milliseconds: p0), index: i);
          } else if ((player.position.inMilliseconds - p0).abs() > 500) {
            await player.seek(Duration(milliseconds: p0));
          }
          c['playing'] == true ? player.play() : player.pause();
        }
      case 'presence_off':
        Discord.clear();
    }
    final cur = idx >= 0 && idx < queue.length ? queue[idx] : null;
    return {
      'name': Platform.localHostname,
      'playing': player.playing,
      'pos': player.position.inMilliseconds,
      'dur': player.duration?.inMilliseconds ?? 0,
      'vol': player.volume,
      'idx': player.currentIndex ?? -1,
      'title': cur == null ? '' : title(cur),
      'artist': cur == null ? '' : artistOf(cur),
      'loop': player.loopMode.index,
      'shuffle': player.shuffleModeEnabled,
    };
  }

  void _look() => showModalBottomSheet(
        context: context,
        backgroundColor: bar,
        showDragHandle: true,
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([accentN, bgN, playerN, eqN, spinN]),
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Equalizer bars'),
                value: eqN.value,
                onChanged: (v) {
                  eqN.value = v;
                  saveLook();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Spinning cover'),
                value: spinN.value,
                onChanged: (v) {
                  spinN.value = v;
                  saveLook();
                },
              ),
              const Text('Version $appVersion', style: TextStyle(color: Colors.white38, fontSize: 12)),
              const SizedBox(height: 8),
              Text('Listened ${fmt(Duration(seconds: listenSec))} · $plays tracks · ${verdict(listenSec)}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              TextButton.icon(onPressed: () => checkUpdate(context, manual: true), icon: const Icon(Icons.system_update_alt_rounded), label: const Text('Check for updates')),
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
    final paths = res.paths.whereType<String>().where((x) => !library.contains(x)).toList();
    for (final f in paths) {
      await readTags(f);
    }
    setState(() => library.addAll(paths));
    await _save();
    _toast('+${paths.length} tracks. ${pick(memes)}');
  }

  AudioSource _src(String f) {
    final c = coverOf(f);
    final tag = MediaItem(
      id: f,
      title: title(f),
      artist: artistOf(f).isEmpty ? null : artistOf(f),
      artUri: c != null && File(c).existsSync() ? Uri.file(c) : null,
    );
    return f.startsWith('http') ? AudioSource.uri(Uri.parse(f), tag: tag) : AudioSource.file(f, tag: tag);
  }

  Future<void> _play(List<String> list, int i) async {
    queue = List.of(list);
    await player.setAudioSource(
      ConcatenatingAudioSource(children: [for (final f in queue) _src(f)]),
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
          if (!mini) _header(),
          if (mini) Align(alignment: Alignment.topRight, child: IconButton(onPressed: _toggleMini, icon: const Icon(Icons.open_in_full_rounded))),
          if (!mini) Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(tab), child: tab == 1 ? _playlistsView() : _libraryView()))),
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
            IconButton(onPressed: _toggleRx, tooltip: 'Receiver mode (TV / PC)', icon: Icon(Icons.cast_connected_rounded, color: rx ? accent : Colors.white54)),
            IconButton(onPressed: _look, tooltip: 'Appearance', icon: const Icon(Icons.palette_outlined)),
            IconButton(onPressed: () => _castTo(''), tooltip: 'Devices', icon: const Icon(Icons.speaker_group_rounded)),
            if (Platform.isWindows) IconButton(onPressed: _toggleMini, tooltip: 'Mini player', icon: const Icon(Icons.picture_in_picture_alt_rounded)),
            IconButton(
              onPressed: tab == 1 ? _newPlaylist : _addMusic,
              icon: Icon(tab == 1 ? Icons.playlist_add_rounded : Icons.add_rounded),
            ),
          ]),
          Text(rx ? 'TV / PC receiver · ${rxIp ?? '…'}' : tagline, style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 12),
          Row(children: [
            for (final (i, t) in ['Library', 'Playlists', 'Favorites'].indexed)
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

  List<String> _view(List<String> base) {
    final q = query.toLowerCase();
    final l = base.where((f) => q.isEmpty || title(f).toLowerCase().contains(q) || artistOf(f).toLowerCase().contains(q)).toList();
    if (sortMode == 1) l.sort((x, y) => title(x).toLowerCase().compareTo(title(y).toLowerCase()));
    if (sortMode == 2) l.sort((x, y) => artistOf(x).toLowerCase().compareTo(artistOf(y).toLowerCase()));
    return l;
  }

  Widget _libraryView() {
    final list = _view(tab == 2 ? library.where(fav.contains).toList() : library);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
        child: Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: InputDecoration(
                hintText: 'Search',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: bar,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
              ),
            ),
          ),
          PopupMenuButton<int>(
            icon: const Icon(Icons.sort_rounded),
            onSelected: (v) => setState(() => sortMode = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('Added')),
              PopupMenuItem(value: 1, child: Text('Title')),
              PopupMenuItem(value: 2, child: Text('Artist')),
            ],
          ),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    library.isEmpty ? pick(emptyLib) : tab == 2 && fav.isEmpty ? 'No favorites yet. Use the track menu ⋮' : 'Nothing found 🗿',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 16),
                  ),
                ),
              )
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) => _trackTile(list[i], () => _play(list, i), onRemove: () async {
                  setState(() {
                    library.remove(list[i]);
                    fav.remove(list[i]);
                  });
                  await _save();
                }),
              ),
      ),
    ]);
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
        onSelected: (v) => _menu(v, path, onRemove),
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'pl', child: Text('Add to playlist')),
          const PopupMenuItem(value: 'info', child: Text('Artist & cover')),
          PopupMenuItem(value: 'fav', child: Text(fav.contains(path) ? 'Remove from favorites' : 'Add to favorites')),
          const PopupMenuItem(value: 'lyrics', child: Text('Attach lyrics (.lrc)')),
          const PopupMenuItem(value: 'cast', child: Text('Devices')),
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
          shuffleBtn(player),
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
          repeatBtn(player),
        ]),
      ]),
    );
  }
}
