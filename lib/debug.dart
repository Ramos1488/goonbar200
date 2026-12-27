import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio/just_audio.dart';

import 'cast.dart';
import 'common.dart';
import 'tools.dart';
import 'update.dart';

const _gray = <double>[0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0, 0, 0, 1, 0];
const _sepia = <double>[0.393, 0.769, 0.189, 0, 0, 0.349, 0.686, 0.168, 0, 0, 0.272, 0.534, 0.131, 0, 0, 0, 0, 0, 1, 0];
const _invert = <double>[-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0];
const _filters = [_gray, _gray, _sepia, _invert];

final _rootKey = GlobalKey();

/// MaterialApp.builder: text size, filters, mirror, slow animations and the chaos effects.
/// The app itself sits under a GlobalKey, so toggling an effect never restarts the app state.
Widget appBuilder(BuildContext ctx, Widget? child) => ListenableBuilder(
      listenable: Listenable.merge([textN, filterN, mirrorN, slowN, discoN, crtN, drunkN, flipN]),
      builder: (_, __) {
        timeDilation = slowN.value;
        Widget w = KeyedSubtree(key: _rootKey, child: child ?? const SizedBox());
        w = MediaQuery(data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textN.value)), child: w);
        if (filterN.value > 0) w = ColorFiltered(colorFilter: ColorFilter.matrix(_filters[filterN.value]), child: w);
        if (drunkN.value) w = DrunkWrap(child: w);
        if (flipN.value) w = Transform.rotate(angle: pi, child: w);
        w = ShakeWrap(child: w);
        if (crtN.value || discoN.value) {
          w = Stack(textDirection: TextDirection.ltr, children: [
            w,
            if (discoN.value) const Positioned.fill(child: IgnorePointer(child: DiscoOverlay())),
            if (crtN.value) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Scan()))),
          ]);
        }
        w = TapFx(child: w);
        return Directionality(textDirection: mirrorN.value ? TextDirection.rtl : TextDirection.ltr, child: w);
      },
    );

class _Scan extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = Colors.black.withValues(alpha: .18);
    for (double y = 0; y < s.height; y += 3) {
      c.drawRect(Rect.fromLTWH(0, y, s.width, 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class DiscoOverlay extends StatefulWidget {
  const DiscoOverlay({super.key});

  @override
  State<DiscoOverlay> createState() => _DiscoState();
}

class _DiscoState extends State<DiscoOverlay> {
  Timer? t;
  double hue = 0;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(milliseconds: 450), (_) => setState(() => hue = Random().nextDouble() * 360));
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(duration: const Duration(milliseconds: 400), color: HSVColor.fromAHSV(.16, hue, 1, 1).toColor());
}

class DrunkWrap extends StatefulWidget {
  final Widget child;
  const DrunkWrap({super.key, required this.child});

  @override
  State<DrunkWrap> createState() => _DrunkState();
}

class _DrunkState extends State<DrunkWrap> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        child: widget.child,
        builder: (_, child) {
          final t = c.value * 2 * pi, sig = 1.2 + sin(t * 3).abs() * 2.5;
          return Transform.rotate(
            angle: sin(t) * .03,
            child: Transform.translate(offset: Offset(sin(t * 2) * 10, cos(t * 3) * 6), child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: sig, sigmaY: sig), child: child)),
          );
        },
      );
}

class ShakeWrap extends StatefulWidget {
  final Widget child;
  const ShakeWrap({super.key, required this.child});

  @override
  State<ShakeWrap> createState() => _ShakeState();
}

class _ShakeState extends State<ShakeWrap> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  void _go() => c.forward(from: 0);

  @override
  void initState() {
    super.initState();
    shakeN.addListener(_go);
  }

  @override
  void dispose() {
    shakeN.removeListener(_go);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        child: widget.child,
        builder: (_, child) => Transform.translate(offset: Offset(sin(c.value * 60) * 12 * (1 - c.value), cos(c.value * 53) * 9 * (1 - c.value)), child: child),
      );
}

class TapFx extends StatefulWidget {
  final Widget child;
  const TapFx({super.key, required this.child});

  @override
  State<TapFx> createState() => _TapFxState();
}

class _TapFxState extends State<TapFx> {
  final pops = <(int, Offset, String)>[];
  int _n = 0;
  static const em = ['🗿', '🔥', '💀', '😎', '🎶', '👑', '⚡', '🤙'];

  void _add(PointerDownEvent e) {
    if (!tapFxN.value) return;
    final id = _n++;
    setState(() => pops.add((id, e.localPosition, em[id % em.length])));
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => pops.removeWhere((p) => p.$1 == id));
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _add,
        child: Stack(textDirection: TextDirection.ltr, children: [
          widget.child,
          for (final p in pops)
            Positioned(
              left: p.$2.dx - 16,
              top: p.$2.dy - 16,
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  builder: (_, v, c) => Opacity(opacity: 1 - v, child: Transform.translate(offset: Offset(0, -60 * v), child: c)),
                  child: Text(p.$3, style: const TextStyle(fontSize: 28, decoration: TextDecoration.none)),
                ),
              ),
            ),
        ]),
      );
}

class HackPage extends StatefulWidget {
  const HackPage({super.key});

  @override
  State<HackPage> createState() => _HackState();
}

class _HackState extends State<HackPage> {
  final lines = <String>[];
  final sc = ScrollController();
  Timer? t;
  static const pool = [
    'Connecting to mainframe',
    'Bypassing firewall [OK]',
    'Injecting sigma.exe',
    'Downloading all the memes',
    'Decrypting vibes',
    'rizz.dll loaded',
    'Hacking the Pentagon',
    'Reversing polarity of the bass',
    'Compiling skibidi.so',
    'Feeding the NPC',
  ];

  @override
  void initState() {
    super.initState();
    final r = Random();
    t = Timer.periodic(const Duration(milliseconds: 110), (_) {
      if (lines.length >= 60) {
        t?.cancel();
        setState(() => lines.add('\n>>> ACCESS GRANTED 🗿 <<<'));
        return;
      }
      setState(() => lines.add('> ${pool[r.nextInt(pool.length)]}… ${r.nextInt(9999).toRadixString(16)}'));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (sc.hasClients) sc.jumpTo(sc.position.maxScrollExtent);
      });
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, title: const Text('root@goonbar', style: TextStyle(color: Color(0xFF00FF66), fontFamily: 'monospace'))),
        body: ListView(controller: sc, padding: const EdgeInsets.all(16), children: [
          for (final l in lines) Text(l, style: const TextStyle(color: Color(0xFF00FF66), fontFamily: 'monospace', fontSize: 13)),
        ]),
      );
}

class BsodPage extends StatelessWidget {
  const BsodPage({super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Scaffold(
          backgroundColor: const Color(0xFF0078D7),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(':(', style: TextStyle(fontSize: 96, color: Colors.white)),
                const SizedBox(height: 16),
                const Text('Your music player ran into a problem: GOONBAR_TOO_SIGMA. We are just collecting some error info.', style: TextStyle(fontSize: 18, color: Colors.white)),
                const SizedBox(height: 24),
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: 100),
                  duration: const Duration(seconds: 5),
                  builder: (_, v, __) => Text('$v% complete', style: const TextStyle(fontSize: 18, color: Colors.white)),
                ),
                const Spacer(),
                const Text('Tap anywhere to pretend this never happened.', style: TextStyle(color: Colors.white70)),
              ]),
            ),
          ),
        ),
      );
}

class InspectorPage extends StatelessWidget {
  const InspectorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = gPlayer;
    return Scaffold(
      appBar: AppBar(title: const Text('Player inspector'), backgroundColor: Colors.transparent),
      body: p == null
          ? const Center(child: Text('No player yet'))
          : StreamBuilder<Duration>(
              stream: p.positionStream,
              builder: (_, s) => Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  'position: ${s.data}\n'
                  'duration: ${p.duration}\n'
                  'buffered: ${p.bufferedPosition}\n'
                  'playing: ${p.playing}\n'
                  'state: ${p.processingState.name}\n'
                  'index: ${p.currentIndex}\n'
                  'speed: ${p.speed}\n'
                  'volume: ${p.volume} (user $userVol)\n'
                  'loop: ${p.loopMode.name}\n'
                  'shuffle: ${p.shuffleModeEnabled}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Colors.white70),
                ),
              ),
            ),
    );
  }
}

class PrefsPage extends StatefulWidget {
  const PrefsPage({super.key});

  @override
  State<PrefsPage> createState() => _PrefsState();
}

class _PrefsState extends State<PrefsPage> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Stored preferences'), backgroundColor: Colors.transparent),
        body: FutureBuilder<SharedPreferences>(
          future: SharedPreferences.getInstance(),
          builder: (_, snap) {
            final sp = snap.data;
            if (sp == null) return const Center(child: CircularProgressIndicator());
            final keys = sp.getKeys().toList()..sort();
            return ListView(children: [
              for (final k in keys)
                ListTile(
                  title: Text(k),
                  subtitle: Text('${sp.get(k)}'.replaceAll('\n', ' '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  onLongPress: () async {
                    await sp.remove(k);
                    if (mounted) setState(() {});
                  },
                ),
            ]);
          },
        ),
      );
}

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

/// Liquid-glass background: a gradient with three big drifting colour blobs.
class GlassBackdrop extends StatefulWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});

  @override
  State<GlassBackdrop> createState() => _GlassBackdropState();
}

class _GlassBackdropState extends State<GlassBackdrop> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget blob(Color col, double s) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [col.withValues(alpha: .55), col.withValues(alpha: 0)])),
      );

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(accent);
    final c2 = hsv.withHue((hsv.hue + 120) % 360).toColor(), c3 = hsv.withHue((hsv.hue + 240) % 360).toColor();
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.alphaBlend(accent.withValues(alpha: .22), bg), bg, Color.alphaBlend(c2.withValues(alpha: .18), bg)]),
        ),
        child: const SizedBox.expand(),
      ),
      AnimatedBuilder(
        animation: c,
        builder: (_, __) => LayoutBuilder(
          builder: (_, k) {
            final w = k.maxWidth, h = k.maxHeight;
            return Stack(children: [
              Positioned(left: w * (-.3 + .5 * c.value), top: h * (.05 + .2 * c.value), child: blob(accent, w * 1.1)),
              Positioned(right: w * (-.35 + .5 * (1 - c.value)), top: h * (.35 + .1 * c.value), child: blob(c2, w * 1.2)),
              Positioned(left: w * (.1 + .3 * (1 - c.value)), bottom: h * (-.15 + .15 * c.value), child: blob(c3, w)),
            ]);
          },
        ),
      ),
      widget.child,
    ]);
  }
}

/// Frosted glass panel: blur, translucent gradient fill and a bright specular rim.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius, blur;
  final EdgeInsetsGeometry? padding;
  const Glass({super.key, required this.child, this.radius = 24, this.blur = 22, this.padding});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: CustomPaint(
            foregroundPainter: _Rim(radius),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white.withValues(alpha: .22), Colors.white.withValues(alpha: .06)]),
              ),
              child: child,
            ),
          ),
        ),
      );
}

class _Rim extends CustomPainter {
  final double r;
  _Rim(this.r);

  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    c.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.7), Radius.circular(r)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: .7), Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: .4)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _Rim o) => o.r != r;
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
          IconButton(
            onPressed: () async {
              final m = await saveText('goonbar-logs.txt', logs.join('\n'));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
            },
            icon: const Icon(Icons.save_alt_rounded),
          ),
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
      listenable: Listenable.merge([glassN, fpsN, slowN, textN, filterN, mirrorN, rainbowN, discoN, crtN, drunkN, flipN, tapFxN]),
      builder: (_, __) => Scaffold(
        appBar: AppBar(title: const Text('Developer panel 🛠️'), backgroundColor: Colors.transparent),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          _s('VISUAL'),
          _sw('Liquid Glass', 'Frosted glass panels over a living gradient', glassN.value, (v) => glassN.value = v),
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
          ListTile(leading: const Text('🫨', style: TextStyle(fontSize: 22)), title: const Text('Shake the screen'), onTap: () => shakeN.value++),
          _s('CHAOS'),
          _sw('Disco overlay', 'Flashing colour lights over the app', discoN.value, (v) => discoN.value = v),
          _sw('CRT scanlines', 'Retro monitor look', crtN.value, (v) => crtN.value = v),
          _sw('Drunk mode', 'Wobbly, blurry, slightly rotated UI', drunkN.value, (v) => drunkN.value = v),
          _sw('Flip UI', 'Everything upside down', flipN.value, (v) => flipN.value = v),
          _sw('Emoji on tap', 'Every tap spawns a floating emoji', tapFxN.value, (v) => tapFxN.value = v),
          ListTile(leading: const Text('💻', style: TextStyle(fontSize: 22)), title: const Text('Hack the Pentagon'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HackPage()))),
          ListTile(leading: const Text('💀', style: TextStyle(fontSize: 22)), title: const Text('Blue screen of death'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BsodPage()))),
          _s('DEBUG'),
          ListTile(leading: const Icon(Icons.monitor_heart_rounded), title: const Text('Player inspector'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const InspectorPage()))),
          ListTile(leading: const Icon(Icons.storage_rounded), title: const Text('Stored preferences (long-press deletes)'), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrefsPage()))),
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
