import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'common.dart';
import 'debug.dart';
import 'fx.dart';
import 'lyrics.dart';
import 'modes.dart';

Widget shuffleBtn(AudioPlayer p) => StreamBuilder<bool>(
      stream: p.shuffleModeEnabledStream,
      builder: (_, s) => IconButton(
        onPressed: () => p.setShuffleModeEnabled(!(s.data ?? false)),
        icon: Icon(Icons.shuffle_rounded, color: (s.data ?? false) ? accent : Colors.white38),
      ),
    );

Widget repeatBtn(AudioPlayer p) => StreamBuilder<LoopMode>(
      stream: p.loopModeStream,
      builder: (_, s) {
        final m = s.data ?? LoopMode.off;
        return IconButton(
          onPressed: () => p.setLoopMode(LoopMode.values[(m.index + 1) % 3]),
          icon: Icon(m == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: m == LoopMode.off ? Colors.white38 : accent),
        );
      },
    );

class NowPlaying extends StatefulWidget {
  final AudioPlayer player;
  final List<String> Function() queue;
  final VoidCallback onCast, onQueue;
  const NowPlaying({super.key, required this.player, required this.queue, required this.onCast, required this.onQueue});

  @override
  State<NowPlaying> createState() => _NowPlayingState();
}

class _NowPlayingState extends State<NowPlaying> with TickerProviderStateMixin {
  late final spin = AnimationController(vsync: this, duration: const Duration(seconds: 16));
  late final eq = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  StreamSubscription<bool>? sub;

  @override
  void initState() {
    super.initState();
    if (widget.player.playing && spinN.value) spin.repeat();
    sub = widget.player.playingStream.listen((p) => p && spinN.value ? spin.repeat() : spin.stop());
  }

  @override
  void dispose() {
    sub?.cancel();
    spin.dispose();
    eq.dispose();
    super.dispose();
  }

  Future<void> _sleep() async {
    final m = await showDialog<int>(
      context: context,
      builder: (_) => SimpleDialog(title: const Text('Sleep timer'), children: [
        for (final v in [0, 15, 30, 60, 90]) SimpleDialogOption(onPressed: () => Navigator.pop(context, v), child: Text(v == 0 ? 'Off' : '$v min')),
      ]),
    );
    if (m == null) return;
    sleepTimer?.cancel();
    if (m > 0) {
      sleepTimer = Timer(Duration(minutes: m), () async {
        final p = widget.player;
        for (var i = 10; i > 0; i--) {
          await p.setVolume(userVol * i / 10);
          await Future.delayed(const Duration(milliseconds: 800));
        }
        await p.pause();
        await p.setVolume(userVol);
      });
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m == 0 ? 'Sleep timer off' : 'Music stops in $m min. Sleep well, sigma 😴')));
  }

  void _fx() => showModalBottomSheet<void>(context: context, backgroundColor: bar, showDragHandle: true, builder: (_) => const FxSheet());

  void _more(String v) {
    if (v == 'sleep') {
      _sleep();
    } else if (v == 'eq') {
      _fx();
    } else if (v == 'car') {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CarPage(player: widget.player)));
    } else if (v.startsWith('speed')) {
      widget.player.setSpeed(double.parse(v.substring(5)));
    }
  }

  void _karaoke() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KaraokePage(player: widget.player, queue: widget.queue)));

  Widget _g(Widget c) => glassN.value ? GlassBackdrop(child: c) : c;

  Widget _gp(Widget w) => glassN.value
      ? Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Glass(radius: 28, padding: const EdgeInsets.symmetric(vertical: 8), child: w))
      : w;

  Widget _card(String? path) {
    final pl = widget.player;
    final cv = path == null ? null : coverOf(path);
    final hasCv = cv != null && File(cv).existsSync();
    return Stack(fit: StackFit.expand, children: [
      if (hasCv)
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Image.file(File(cv), fit: BoxFit.cover, color: Colors.black54, colorBlendMode: BlendMode.darken),
        )
      else
        AnimatedBuilder(
          animation: eq,
          builder: (_, __) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1 + eq.value, -1),
                end: Alignment(1, 1 - eq.value),
                colors: [accent.withValues(alpha: .45), bg, accent.withValues(alpha: .2)],
              ),
            ),
          ),
        ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(context)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.lyrics_rounded), tooltip: 'Karaoke', onPressed: _karaoke),
                  IconButton(icon: const Icon(Icons.queue_music_rounded), onPressed: widget.onQueue),
                  IconButton(icon: const Icon(Icons.cast_rounded), onPressed: path == null ? null : widget.onCast),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: _more,
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'sleep', child: Text('Sleep timer')),
                      const PopupMenuItem(value: 'eq', child: Text('Equalizer')),
                      const PopupMenuItem(value: 'car', child: Text('Car mode')),
                      for (final v in [0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem(value: 'speed$v', child: Text('Speed ${v}x')),
                    ],
                  ),
            ]),
            const Spacer(),
            Center(
              child: StreamBuilder<bool>(
                stream: pl.playingStream,
                builder: (_, s) => AnimatedScale(
                  scale: (s.data ?? false) ? 1 : .86,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40, offset: Offset(0, 20))],
                    ),
                    child: path == null ? const SizedBox(width: 300, height: 300) : coverBox(path, 300, false, radius: 32),
                  ),
                ),
              ),
            ),
            const Spacer(),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Column(key: ValueKey(path), crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(path == null ? '—' : title(path), maxLines: 2, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                Text(path == null || artistOf(path).isEmpty ? 'Unknown artist' : artistOf(path), style: TextStyle(color: accent, fontSize: 16)),
              ]),
            ),
            LyricsLine(player: pl, path: path),
            StreamBuilder<Duration>(
              stream: pl.positionStream,
              builder: (_, ps) {
                final pos = ps.data ?? Duration.zero, dur = pl.duration ?? Duration.zero;
                final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                return Column(children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(trackHeight: 8, thumbShape: SliderComponentShape.noThumb, overlayShape: SliderComponentShape.noOverlay),
                    child: Slider(value: pos.inMilliseconds.clamp(0, max.toInt()).toDouble(), max: max, onChanged: (v) => pl.seek(Duration(milliseconds: v.toInt()))),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(fmt(pos), style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    Text(fmt(dur), style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ]);
              },
            ),
            StreamBuilder<bool>(
              stream: pl.playingStream,
              builder: (_, s) {
                final on = s.data ?? false;
                return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  shuffleBtn(pl),
                      IconButton(iconSize: 40, onPressed: pl.seekToPrevious, icon: const Icon(Icons.skip_previous_rounded)),
                  IconButton.filled(
                    iconSize: 44,
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      fixedSize: const Size(76, 76),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(on ? 38 : 24)),
                    ),
                    onPressed: () => on ? pl.pause() : pl.play(),
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                      child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(on)),
                    ),
                  ),
                  IconButton(iconSize: 40, onPressed: pl.seekToNext, icon: const Icon(Icons.skip_next_rounded)),
                      repeatBtn(pl),
                ]);
              },
            ),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final pl = widget.player;
    return Scaffold(
      body: _g(ValueListenableBuilder<int>(
        valueListenable: metaTick,
        builder: (_, __, ___) => StreamBuilder<int?>(
        stream: pl.currentIndexStream,
        builder: (_, snap) {
          final q = widget.queue();
          final i = snap.data ?? pl.currentIndex ?? -1;
          final path = i >= 0 && i < q.length ? q[i] : null;
          if (playerN.value == 1) return _card(path);
          return Container(
            decoration: glassN.value ? null : BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.5),
                radius: 1.2,
                colors: [Color.alphaBlend(accent.withValues(alpha: .18), bg), bg],
              ),
            ),
            child: SafeArea(
              child: Column(children: [
                Row(children: [
                  IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(context)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.lyrics_rounded), tooltip: 'Karaoke', onPressed: _karaoke),
                  IconButton(icon: const Icon(Icons.queue_music_rounded), onPressed: widget.onQueue),
                  IconButton(icon: const Icon(Icons.cast_rounded), onPressed: path == null ? null : widget.onCast),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: _more,
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'sleep', child: Text('Sleep timer')),
                      const PopupMenuItem(value: 'eq', child: Text('Equalizer')),
                      const PopupMenuItem(value: 'car', child: Text('Car mode')),
                      for (final v in [0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem(value: 'speed$v', child: Text('Speed ${v}x')),
                    ],
                  ),
                ]),
                const Spacer(),
                AnimatedBuilder(
                  animation: eq,
                  builder: (_, child) {
                    final g = pl.playing ? 20 + 16 * sin(eq.value * 2 * pi).abs() : 8.0;
                    return Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(color: accent.withValues(alpha: .35), blurRadius: g * 2, spreadRadius: g / 4),
                      ]),
                      child: child,
                    );
                  },
                  child: RotationTransition(
                    turns: spin,
                    child: ClipOval(child: SizedBox(width: 240, height: 240, child: path == null ? const SizedBox() : coverBox(path, 240, false))),
                  ),
                ),
                const SizedBox(height: 28),
                if (eqN.value) SizedBox(
                  height: 44,
                  child: AnimatedBuilder(
                    animation: eq,
                    builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (var b = 0; b < 22; b++)
                        Container(
                          width: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: pl.playing ? 6 + 34 * sin(eq.value * 2 * pi * (1 + b % 3) + b).abs() : 6,
                          decoration: BoxDecoration(color: accent.withValues(alpha: .8), borderRadius: BorderRadius.circular(3)),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a), child: c),
                  ),
                  child: Column(key: ValueKey(path), children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(path == null ? '—' : title(path), maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    Text(path == null || artistOf(path).isEmpty ? 'Unknown artist' : artistOf(path), style: const TextStyle(color: Colors.white54)),
                  ]),
                ),
                _gp(Column(mainAxisSize: MainAxisSize.min, children: [
                LyricsLine(player: pl, path: path),
                StreamBuilder<Duration>(
                  stream: pl.positionStream,
                  builder: (_, ps) {
                    final pos = ps.data ?? Duration.zero, dur = pl.duration ?? Duration.zero;
                    final max = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(children: [
                        Text(fmt(pos), style: const TextStyle(fontSize: 12, color: Colors.white54)),
                        Expanded(child: Slider(value: pos.inMilliseconds.clamp(0, max.toInt()).toDouble(), max: max, onChanged: (v) => pl.seek(Duration(milliseconds: v.toInt())))),
                        Text(fmt(dur), style: const TextStyle(fontSize: 12, color: Colors.white54)),
                      ]),
                    );
                  },
                ),
                StreamBuilder<bool>(
                  stream: pl.playingStream,
                  builder: (_, s) {
                    final on = s.data ?? false;
                    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      shuffleBtn(pl),
                      IconButton(iconSize: 40, onPressed: pl.seekToPrevious, icon: const Icon(Icons.skip_previous_rounded)),
                      const SizedBox(width: 12),
                      IconButton.filled(
                        iconSize: 44,
                        style: IconButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black),
                        onPressed: () => on ? pl.pause() : pl.play(),
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(on)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(iconSize: 40, onPressed: pl.seekToNext, icon: const Icon(Icons.skip_next_rounded)),
                      repeatBtn(pl),
                    ]);
                  },
                ),
                ])),
                const Spacer(),
              ]),
            ),
          );
        },
      ))),
    );
  }
}
