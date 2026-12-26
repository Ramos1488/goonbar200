import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'cast.dart';
import 'common.dart';
import 'update.dart';

const _gray = <double>[0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0, 0, 0, 1, 0];
const _sepia = <double>[0.393, 0.769, 0.189, 0, 0, 0.349, 0.686, 0.168, 0, 0, 0.272, 0.534, 0.131, 0, 0, 0, 0, 0, 1, 0];
const _invert = <double>[-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0];
const _filters = [_gray, _gray, _sepia, _invert];

/// MaterialApp.builder: text size, color filters, mirrored UI and slow animations.
Widget appBuilder(BuildContext ctx, Widget? child) => ListenableBuilder(
      listenable: Listenable.merge([textN, filterN, mirrorN, slowN]),
      builder: (_, __) {
        timeDilation = slowN.value;
        Widget w = MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textN.value)),
          child: child ?? const SizedBox(),
        );
        if (filterN.value > 0) w = ColorFiltered(colorFilter: ColorFilter.matrix(_filters[filterN.value]), child: w);
        if (mirrorN.value) w = Directionality(textDirection: TextDirection.rtl, child: w);
        return w;
      },
    );

Timer? _rb;
double _hue = 0;
Color? _prev;

void setRainbow(bool on) {
  rainbowN.value = on;
  _rb?.cancel();
  if (on) {
    _prev = accent;
    _rb = Timer.periodic(const Duration(milliseconds: 300), (_) {
      _hue = (_hue + 8) % 360;
      accentN.value = HSVColor.fromAHSV(1, _hue, .75, 1).toColor();
    });
  } else if (_prev != null) {
    accentN.value = _prev!;
  }
}

/// Liquid-glass style background: slowly drifting blurred colour blobs.
class GlassBackdrop extends StatefulWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});

  @override
  State<GlassBackdrop> createState() => _GlassBackdropState();
}

class _GlassBackdropState extends State<GlassBackdrop> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget blob(Color col, double s) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [col.withValues(alpha: .5), col.withValues(alpha: 0)])),
      );

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(accent);
    final other = hsv.withHue((hsv.hue + 140) % 360).toColor();
    return Stack(fit: StackFit.expand, children: [
      AnimatedBuilder(
        animation: c,
        builder: (_, __) => Stack(children: [
          Positioned(left: -90 + 140 * c.value, top: 60 + 80 * c.value, child: blob(accent, 340)),
          Positioned(right: -110 + 160 * (1 - c.value), bottom: 140 - 60 * c.value, child: blob(other, 380)),
        ]),
      ),
      widget.child,
    ]);
  }
}

void memeRain(BuildContext context) {
  final o = Overlay.of(context);
  final r = Random();
  const emojis = ['🗿', '🔥', '💀', '😎', '🎧', '🎶', '👑', '🤙', '🐸', '⚡'];
  late OverlayEntry e;
  e = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (_, k) => Stack(children: [
            for (var i = 0; i < 30; i++)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 2200 + r.nextInt(2400)),
                curve: Curves.easeIn,
                builder: (_, v, child) => Positioned(left: r.nextDouble() * 0 + (i / 30) * (k.maxWidth - 30), top: -40 + v * (k.maxHeight + 60), child: child!),
                child: Text(emojis[(i * 7 + r.nextInt(3)) % emojis.length], style: const TextStyle(fontSize: 28)),
              ),
          ]),
        ),
      ),
    ),
  );
  o.insert(e);
  Future.delayed(const Duration(seconds: 6), e.remove);
}

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Logs'), backgroundColor: Colors.transparent, actions: [
          IconButton(onPressed: () => Clipboard.setData(ClipboardData(text: logs.join('\n'))), icon: const Icon(Icons.copy_rounded)),
          IconButton(onPressed: logs.clear, icon: const Icon(Icons.delete_outline_rounded)),
        ]),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(logs.isEmpty ? 'No events yet.' : logs.reversed.join('\n'), style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white70)),
        ),
      );
}

class DebugPage extends StatefulWidget {
  final Map<String, Future<void> Function()> actions;
  const DebugPage({super.key, required this.actions});

  @override
  State<DebugPage> createState() => _DebugPageState();
}

class _DebugPageState extends State<DebugPage> {
  String? ip;

  @override
  void initState() {
    super.initState();
    Cast.localIp().then((v) {
      if (mounted) setState(() => ip = v);
    });
  }

  Widget _s(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 22, 16, 6), child: Text(t, style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 13)));

  Widget _sw(String t, String sub, bool v, void Function(bool) f) => SwitchListTile(
        title: Text(t),
        subtitle: Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 12)),
        value: v,
        onChanged: (x) {
          f(x);
          saveLook();
        },
      );

  void _resetLook() {
    setRainbow(false);
    accentN.value = const Color(0xFFB4FF3C);
    bgN.value = 0;
    playerN.value = 0;
    eqN.value = true;
    spinN.value = true;
    glassN.value = false;
    fpsN.value = false;
    slowN.value = 1;
    textN.value = 1;
    filterN.value = 0;
    mirrorN.value = false;
    saveLook();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([glassN, fpsN, slowN, textN, filterN, mirrorN, rainbowN]),
      builder: (_, __) => Scaffold(
        appBar: AppBar(title: const Text('Developer panel 🛠️'), backgroundColor: Colors.transparent),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          _s('VISUAL'),
          _sw('Liquid Glass', 'Frosted glass player over a moving gradient', glassN.value, (v) => glassN.value = v),
          _sw('Performance overlay', 'Shows the FPS graph', fpsN.value, (v) => fpsN.value = v),
          _sw('Rainbow accent', 'The accent colour cycles through all hues', rainbowN.value, setRainbow),
          _sw('Mirror UI', 'Right-to-left layout', mirrorN.value, (v) => mirrorN.value = v),
          ListTile(
            title: const Text('Colour filter'),
            subtitle: Wrap(spacing: 8, children: [
              for (final e in ['None', 'Grayscale', 'Sepia', 'Invert'].indexed)
                ChoiceChip(label: Text(e.$2), selected: filterN.value == e.$1, onSelected: (_) {
                  filterN.value = e.$1;
                  saveLook();
                }),
            ]),
          ),
          ListTile(
            title: Text('Animation speed: ${slowN.value.toStringAsFixed(1)}× slower'),
            subtitle: Slider(min: 1, max: 10, divisions: 18, value: slowN.value, onChanged: (v) => slowN.value = v, onChangeEnd: (_) => saveLook()),
          ),
          ListTile(
            title: Text('Text size: ${(textN.value * 100).round()}%'),
            subtitle: Slider(min: .8, max: 1.6, divisions: 8, value: textN.value, onChanged: (v) => textN.value = v, onChangeEnd: (_) => saveLook()),
          ),
          _s('FUN'),
          ListTile(leading: const Text('🗿', style: TextStyle(fontSize: 22)), title: const Text('Meme rain'), onTap: () => memeRain(context)),
          _s('DEBUG'),
          ListTile(leading: const Icon(Icons.terminal_rounded), title: Text('Logs (${logs.length})'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LogsPage()))),
          ListTile(leading: const Icon(Icons.system_update_alt_rounded), title: const Text('Force update check'), onTap: () => checkUpdate(context, manual: true)),
          ListTile(leading: const Icon(Icons.restart_alt_rounded), title: const Text('Reset appearance'), onTap: _resetLook),
          ListTile(
            leading: const Icon(Icons.history_toggle_off_rounded),
            title: const Text('Reset listening stats'),
            onTap: () async {
              await widget.actions['resetStats']!();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stats reset')));
            },
          ),
          ListTile(
            leading: const Icon(Icons.visibility_off_rounded),
            title: const Text('Hide developer mode'),
            onTap: () {
              devN.value = false;
              saveLook();
              Navigator.pop(context);
            },
          ),
          _s('DEVICE'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SelectableText(
              'Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}\n'
              'Host: ${Platform.localHostname} · IP: ${ip ?? '…'}\n'
              'Executable: ${Platform.resolvedExecutable}\n'
              'Data dir: $docsDir\n'
              'App version: $appVersion · Dart ${Platform.version.split(' ').first}\n'
              'Ports: 45454 (discovery), 45455 (control), 45456 (files)',
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white60),
            ),
          ),
        ]),
      ),
    );
  }
}
