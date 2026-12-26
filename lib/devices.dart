import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'cast.dart';
import 'common.dart';
import 'lyrics.dart';

String? castTarget; // null = this device
String? relayHost; // PC that shows my music in Discord
final knownDevs = <String, String>{};
final syncPeers = <String>{}; // devices playing in sync with this one

class DevicesSheet extends StatefulWidget {
  final AudioPlayer player;
  final List<String> Function() queue;
  final VoidCallback onRelay;
  const DevicesSheet({super.key, required this.player, required this.queue, required this.onRelay});

  @override
  State<DevicesSheet> createState() => _DevicesSheetState();
}

class _DevicesSheetState extends State<DevicesSheet> {
  Map<String, dynamic> st = {};
  Timer? timer;
  bool scanning = false;

  @override
  void initState() {
    super.initState();
    _scan();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => _send({'cmd': 'state'}));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() => scanning = true);
    try {
      knownDevs.addAll(await Cast.discover());
    } catch (_) {}
    if (mounted) setState(() => scanning = false);
  }

  Future<void> _send(Map<String, dynamic> c) async {
    final t = castTarget;
    if (t == null) return;
    try {
      final s = await Cast.cmd(t, c);
      if (mounted) setState(() => st = s);
    } catch (_) {}
  }

  Future<void> _cast(String ip, {bool keep = false}) async {
    final q = widget.queue(), pl = widget.player;
    if (q.isEmpty) return;
    try {
      final items = [
        for (final f in q)
          {
            'url': f.startsWith('http') ? f : await Cast.serve(ip, f),
            'title': title(f),
            'artist': artistOf(f),
            'lrc': lyricsRaw(f),
            'cover': (coverOf(f) != null && File(coverOf(f)!).existsSync()) ? await Cast.serve(ip, coverOf(f)!) : null,
          }
      ];
      final s = await Cast.cmd(ip, {
        'cmd': 'play',
        'items': items,
        'index': pl.currentIndex ?? 0,
        'pos': pl.position.inMilliseconds,
        'loop': pl.loopMode.index,
        'shuffle': pl.shuffleModeEnabled,
      });
      if (!keep) {
        pl.pause();
        if (mounted) setState(() {
          castTarget = ip;
          st = s;
        });
      }
    } catch (e) {
      dlog('cast $ip: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not reach that device 🗿')));
    }
  }

  Future<void> _back() async {
    final t = castTarget, pl = widget.player;
    if (t != null) {
      final i = (st['idx'] as int?) ?? -1, pos = (st['pos'] as int?) ?? 0;
      try {
        await Cast.cmd(t, {'cmd': 'pause'});
      } catch (_) {}
      if (i >= 0) {
        await pl.seek(Duration(milliseconds: pos), index: i);
        pl.play();
      }
    }
    setState(() => castTarget = null);
  }

  Future<void> _addIp() async {
    final c = TextEditingController();
    final ip = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Device IP, e.g. 192.168.1.23')),
        actions: [TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Add'))],
      ),
    );
    if (ip == null || ip.isEmpty) return;
    try {
      knownDevs[ip] = (await Cast.cmd(ip, {'cmd': 'state'}))['name'] ?? ip;
    } catch (_) {
      knownDevs[ip] = ip;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pl = widget.player, t = castTarget, remote = t != null;
    final vol = remote ? ((st['vol'] as num?)?.toDouble() ?? 1.0) : userVol;
    final dur = (st['dur'] as int?) ?? 0, pos = (st['pos'] as int?) ?? 0;
    final on = st['playing'] == true, shuf = st['shuffle'] == true, loop = (st['loop'] as int?) ?? 0;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('Devices', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const Spacer(),
            scanning ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : IconButton(onPressed: _scan, icon: const Icon(Icons.refresh_rounded)),
            IconButton(onPressed: _addIp, tooltip: 'Add by IP', icon: const Icon(Icons.add_link_rounded)),
          ]),
          ListTile(leading: Icon(Icons.smartphone_rounded, color: remote ? null : accent), title: const Text('This device'), onTap: remote ? _back : null),
          for (final e in knownDevs.entries)
            ListTile(
              leading: Icon(Icons.tv_rounded, color: t == e.key ? accent : null),
              title: Text(e.value),
              subtitle: Text(e.key, style: const TextStyle(color: Colors.white38)),
              onTap: () => _cast(e.key),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Listen together (synced)',
                  icon: Icon(Icons.sync_rounded, color: syncPeers.contains(e.key) ? accent : Colors.white38),
                  onPressed: () async {
                    if (syncPeers.contains(e.key)) {
                      syncPeers.remove(e.key);
                    } else {
                      await _cast(e.key, keep: true);
                      syncPeers.add(e.key);
                    }
                    setState(() {});
                  },
                ),
                IconButton(
                  tooltip: 'Show my music in Discord via this PC',
                  icon: Icon(Icons.forum_rounded, color: relayHost == e.key ? accent : Colors.white38),
                  onPressed: () {
                    relayHost = relayHost == e.key ? null : e.key;
                    widget.onRelay();
                    setState(() {});
                  },
                ),
              ]),
            ),
          const Divider(),
          if (remote) ...[
            Text('${st['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${st['artist'] ?? ''}', style: const TextStyle(color: Colors.white54)),
            Slider(
              value: pos.clamp(0, dur > 0 ? dur : 1).toDouble(),
              max: dur > 0 ? dur.toDouble() : 1,
              onChanged: (v) => setState(() => st = {...st, 'pos': v.toInt()}),
              onChangeEnd: (v) => _send({'cmd': 'seek', 'ms': v.toInt()}),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: () => _send({'cmd': 'shuffle', 'v': !shuf}), icon: Icon(Icons.shuffle_rounded, color: shuf ? accent : Colors.white38)),
              IconButton(iconSize: 36, onPressed: () => _send({'cmd': 'prev'}), icon: const Icon(Icons.skip_previous_rounded)),
              IconButton.filled(
                iconSize: 40,
                style: IconButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
                onPressed: () => _send({'cmd': on ? 'pause' : 'resume'}),
                icon: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              IconButton(iconSize: 36, onPressed: () => _send({'cmd': 'next'}), icon: const Icon(Icons.skip_next_rounded)),
              IconButton(
                onPressed: () => _send({'cmd': 'loop', 'v': (loop + 1) % 3}),
                icon: Icon(loop == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: loop == 0 ? Colors.white38 : accent),
              ),
            ]),
          ],
          Row(children: [
            const Icon(Icons.volume_up_rounded),
            Expanded(
              child: Slider(
                value: vol.clamp(0.0, 1.0),
                onChanged: (v) {
                  if (remote) {
                    setState(() => st = {...st, 'vol': v});
                  } else {
                    userVol = v;
                    pl.setVolume(v);
                    setState(() {});
                  }
                },
                onChangeEnd: (v) => remote ? _send({'cmd': 'volume', 'v': v}) : null,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
