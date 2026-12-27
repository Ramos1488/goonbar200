import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'common.dart';
import 'debug.dart';
import 'discord.dart';
import 'lastfm.dart';
import 'modes.dart';
import 'rules.dart';
import 'wrapped.dart';
import 'fx.dart';
import 'soundcloud.dart';
import 'update.dart';

class SettingsPage extends StatefulWidget {
  final bool Function() isRx;
  final String? Function() rxIp;
  final Future<void> Function() onRx, onRescan;
  final int Function() sec, plays, lib;
  final Map<String, Future<void> Function()> actions;
  const SettingsPage({super.key, required this.isRx, required this.rxIp, required this.onRx, required this.onRescan, required this.sec, required this.plays, required this.lib, required this.actions});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final idC = TextEditingController(text: discordId);
  late final scIdC = TextEditingController(text: scId);
  late final scSecC = TextEditingController(text: scSecret);

  Widget _h(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
        child: Text(t, style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 13)),
      );

  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  int taps = 0;
  final _ctl = <String, TextEditingController>{};
  final lfmPass = TextEditingController();

  TextEditingController _c(String k) => _ctl.putIfAbsent(k, () => TextEditingController(text: kv[k] ?? ''));

  Widget _kv(String k, String label, {bool obscure = false}) => TextField(
        controller: _c(k),
        obscureText: obscure,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => kv[k] = v.trim(),
      );

  Widget _act(IconData i, String t, String key, {String? sub}) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(i),
        title: Text(t),
        subtitle: sub == null ? null : Text(sub),
        onTap: () async {
          await widget.actions[key]!();
          if (mounted) setState(() {});
        },
      );

  Widget _achievements() {
    final ach = <(String, bool)>[
      ('🎧 First play', widget.plays() >= 1),
      ('🔥 1 hour', widget.sec() >= 3600),
      ('🗿 10 hours', widget.sec() >= 36000),
      ('👑 50 hours', widget.sec() >= 180000),
      ('📚 50 tracks', widget.lib() >= 50),
      ('🏛 500 tracks', widget.lib() >= 500),
      ('❤️ 10 favorites', fav.length >= 10),
      ('🎯 100 plays', widget.plays() >= 100),
    ];
    final top = artistPlays.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Achievements', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final a in ach) Chip(label: Text(a.$2 ? a.$1 : '🔒 ${a.$1.split(' ').skip(1).join(' ')}'), backgroundColor: a.$2 ? accent.withValues(alpha: .25) : bar),
      ]),
      if (top.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Top artists', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in top.take(5)) Text('${e.key} · ${e.value} plays', style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    ]);
  }

  @override
  void dispose() {
    saveLook();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([accentN, bgN, playerN, eqN, spinN, devN, autoLyN, fadeN]),
      builder: (_, __) => Scaffold(
        appBar: AppBar(title: const Text('Settings'), backgroundColor: Colors.transparent, elevation: 0),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
          _h('APPEARANCE'),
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
          const SizedBox(height: 16),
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
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final e in ['Vinyl player', 'Card player'].indexed)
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
          _h('PLAYER'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.equalizer_rounded),
            title: const Text('Equalizer & bass boost'),
            onTap: () => showModalBottomSheet<void>(context: context, backgroundColor: bar, showDragHandle: true, builder: (_) => const FxSheet()),
          ),
          _h('TV / PC RECEIVER'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Receive music from other devices'),
            subtitle: Text(widget.isRx() ? 'Listening · ${widget.rxIp() ?? '…'}' : 'Turn this on on your TV or PC'),
            value: widget.isRx(),
            onChanged: (_) async {
              await widget.onRx();
              if (mounted) setState(() {});
            },
          ),
          _h('DISCORD'),
          if (Platform.isWindows) ...[
            TextField(
              controller: idC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Discord Application ID',
                helperText: 'discord.com/developers/applications → New Application → copy Application ID',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              FilledButton(
                onPressed: () async {
                  discordId = idC.text.trim();
                  await saveLook();
                  await Discord.init(discordId);
                  if (mounted) setState(() {});
                },
                child: const Text('Save & connect'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () async {
                  final n = DateTime.now().millisecondsSinceEpoch;
                  await Discord.set('GoonBar200 test', n, n + 120000);
                  if (mounted) setState(() {});
                },
                child: const Text('Test'),
              ),
            ]),
            const SizedBox(height: 8),
            Text('Status: ${Discord.status}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const Text('Discord desktop must be open, and Settings → Activity Privacy → "Share my activity" must be on.', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ] else
            const Text('Rich Presence runs in the PC app. Open Devices, then tap the forum icon next to your PC: your phone music will show in Discord there.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          _h('SOUNDCLOUD'),
          TextField(controller: scIdC, decoration: const InputDecoration(labelText: 'Client ID')),
          TextField(controller: scSecC, obscureText: true, decoration: const InputDecoration(labelText: 'Client secret')),
          const SizedBox(height: 12),
          Row(children: [
            FilledButton(
              onPressed: () async {
                scId = scIdC.text.trim();
                scSecret = scSecC.text.trim();
                SC.reset();
                await saveLook();
                _say('SoundCloud keys saved 🎧');
              },
              child: const Text('Save'),
            ),
          ]),
          const SizedBox(height: 8),
          const Text('Create an app at soundcloud.com/you/apps and paste its Client ID and secret. Search and streaming need internet. Tracks whose uploader allows downloads can be saved for offline.', style: TextStyle(color: Colors.white38, fontSize: 12)),
          _h('MORE SOURCES'),
          _kv('jmId', 'Jamendo Client ID'),
          const Text('Free music with open licences. Register at developer.jamendo.com. Tracks that allow downloads can be saved offline.', style: TextStyle(color: Colors.white38, fontSize: 12)),
          _h('LYRICS & PLAYBACK'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Find synced lyrics automatically'),
            subtitle: const Text('Uses the free LRCLIB database', style: TextStyle(fontSize: 12)),
            value: autoLyN.value,
            onChanged: (v) {
              autoLyN.value = v;
              saveLook();
            },
          ),
          const Text('Fade in / out between tracks'),
          Wrap(spacing: 8, children: [
            for (final s in [0, 2, 4, 6])
              ChoiceChip(
                label: Text(s == 0 ? 'Off' : '${s}s'),
                selected: fadeN.value == s,
                onSelected: (_) {
                  fadeN.value = s;
                  saveLook();
                },
              ),
          ]),
          _h('LAST.FM'),
          _kv('lfmKey', 'API key'),
          _kv('lfmSecret', 'Shared secret', obscure: true),
          _kv('lfmUser', 'Username'),
          TextField(controller: lfmPass, obscureText: true, decoration: const InputDecoration(labelText: 'Password (used once, not saved)')),
          const SizedBox(height: 12),
          Row(children: [
            FilledButton(
              onPressed: () async {
                await saveLook();
                final m = await Lfm.login(kv['lfmUser'] ?? '', lfmPass.text);
                lfmPass.clear();
                _say(m);
                if (mounted) setState(() {});
              },
              child: const Text('Connect'),
            ),
            const SizedBox(width: 12),
            Text(Lfm.ready ? 'Connected ✓' : 'Not connected', style: const TextStyle(color: Colors.white54)),
          ]),
          _h('TELEGRAM'),
          _kv('tgToken', 'Bot token', obscure: true),
          _kv('tgChat', 'Chat ID'),
          const Text('Track menu → Send to Telegram sends saved files through your bot.', style: TextStyle(color: Colors.white38, fontSize: 12)),
          _h('REMOTE & PARTY'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Web remote & party mode'),
            subtitle: const Text('Control music or add tracks from any browser on your Wi-Fi', style: TextStyle(fontSize: 12)),
            value: webPin.isNotEmpty,
            onChanged: (v) async {
              if (v && !widget.isRx()) await widget.onRx();
              if (v) {
                kv['webPin'] = '${1000 + Random().nextInt(9000)}';
              } else {
                kv.remove('webPin');
              }
              await saveLook();
              if (mounted) setState(() {});
            },
          ),
          if (webPin.isNotEmpty && widget.rxIp() != null) ...[
            Center(child: Container(padding: const EdgeInsets.all(8), color: Colors.white, child: QrImageView(data: 'http://${widget.rxIp()}:45455/?pin=$webPin', size: 170))),
            const SizedBox(height: 6),
            SelectableText('http://${widget.rxIp()}:45455/?pin=$webPin', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ],
          _h('TELEGRAM REMOTE'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Control the player from your bot'),
            subtitle: const Text('/play /pause /next /prev /now /vol 50 /fav, only from your chat ID', style: TextStyle(fontSize: 12)),
            value: kv['tgRemote'] == '1',
            onChanged: (v) async {
              kv['tgRemote'] = v ? '1' : '0';
              await saveLook();
              await widget.actions['tg']!();
              if (mounted) setState(() {});
            },
          ),
          _h('EXTRAS'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Accent colour from album cover'),
            value: kv['dynAccent'] == '1',
            onChanged: (v) async {
              kv['dynAccent'] = v ? '1' : '0';
              await saveLook();
              if (mounted) setState(() {});
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_rounded),
            title: const Text('Automations'),
            subtitle: const Text('When a track starts, do something'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RulesPage())),
          ),
          _h('LIBRARY'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.image_search_rounded),
            title: const Text('Rescan tags & covers'),
            subtitle: const Text('Fills missing artist, title and cover from the files'),
            onTap: () async {
              await widget.onRescan();
              _say('Done 🎶');
            },
          ),
          _act(Icons.folder_open_rounded, 'Import folder', 'folder', sub: 'Adds all tracks, new files are picked up on start'),
          _act(Icons.playlist_add_check_rounded, 'Import playlist (.m3u)', 'm3u'),
          _act(Icons.backup_rounded, 'Back up settings & library', 'backup'),
          _act(Icons.restore_rounded, 'Restore from backup', 'restore'),
          _act(Icons.casino_rounded, 'Track of the day 🎲', 'totd'),
          _act(Icons.copy_all_rounded, 'Find duplicates', 'dupes'),
          _act(Icons.image_search_rounded, 'Fill missing covers & artists online', 'covers', sub: 'MusicBrainz, about 1 track per second'),
          _h('ABOUT'),
          GestureDetector(
            onTap: () {
              taps++;
              if (devN.value) {
                _say('Developer mode is already on 🛠️');
              } else if (taps >= 7) {
                devN.value = true;
                saveLook();
                _say('Developer mode unlocked 🛠️');
              } else if (taps >= 3) {
                _say('${7 - taps} more taps to unlock developer mode…');
              }
            },
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('GoonBar200 · version $appVersion', style: const TextStyle(color: Colors.white54))),
          ),
          if (devN.value)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.developer_mode_rounded, color: accent),
              title: const Text('Developer panel'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DebugPage(actions: widget.actions))),
            ),
          const SizedBox(height: 8),
          _achievements(),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.auto_awesome_rounded),
            title: const Text('Your Wrapped'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WrappedPage(sec: widget.sec(), plays: widget.plays(), lib: widget.lib()))),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.directions_car_filled_rounded),
            title: const Text('Car mode'),
            onTap: () {
              final p = gPlayer;
              if (p != null) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CarPage(player: p)));
            },
          ),
          const SizedBox(height: 4),
          Text('Listened ${fmt(Duration(seconds: widget.sec()))} · ${widget.plays()} tracks · ${verdict(widget.sec())}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          TextButton.icon(
            onPressed: () => checkUpdate(context, manual: true),
            icon: const Icon(Icons.system_update_alt_rounded),
            label: const Text('Check for updates'),
          ),
        ]),
      ),
    );
  }
}
