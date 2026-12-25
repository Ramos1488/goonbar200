import 'dart:io';

import 'package:flutter/material.dart';

import 'common.dart';
import 'discord.dart';
import 'fx.dart';
import 'soundcloud.dart';
import 'update.dart';

class SettingsPage extends StatefulWidget {
  final bool Function() isRx;
  final String? Function() rxIp;
  final Future<void> Function() onRx, onRescan;
  final int Function() sec, plays;
  const SettingsPage({super.key, required this.isRx, required this.rxIp, required this.onRx, required this.onRescan, required this.sec, required this.plays});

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([accentN, bgN, playerN, eqN, spinN]),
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
          _h('ABOUT'),
          Text('GoonBar200 · version $appVersion', style: const TextStyle(color: Colors.white54)),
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
