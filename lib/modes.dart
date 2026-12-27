import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart' show MediaItem;

import 'common.dart';
import 'lyrics.dart';

/// Full-screen synced lyrics.
class KaraokePage extends StatelessWidget {
  final AudioPlayer player;
  final List<String> Function() queue;
  const KaraokePage({super.key, required this.player, required this.queue});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: bg,
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Karaoke')),
        body: StreamBuilder<int?>(
          stream: player.currentIndexStream,
          builder: (_, snap) {
            final q = queue();
            final i = snap.data ?? player.currentIndex ?? -1;
            final path = i >= 0 && i < q.length ? q[i] : null;
            final ly = path == null ? <(Duration, String)>[] : lyricsFor(path);
            if (ly.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No synced lyrics for this track.\nTrack menu → Find lyrics online.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
                ),
              );
            }
            return StreamBuilder<Duration>(
              stream: player.positionStream,
              builder: (_, ps) {
                final cur = ly.lastIndexWhere((e) => e.$1 <= (ps.data ?? Duration.zero));
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (var k = cur - 2; k <= cur + 3; k++)
                      if (k >= 0 && k < ly.length)
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 300),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: k == cur ? 30 : 18, fontWeight: k == cur ? FontWeight.w800 : FontWeight.w500, color: k == cur ? accent : Colors.white38),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                            child: Text(ly[k].$2.isEmpty ? '♪' : ly[k].$2, textAlign: TextAlign.center),
                          ),
                        ),
                  ]),
                );
              },
            );
          },
        ),
      );
}

/// Big-button mode for the car.
class CarPage extends StatelessWidget {
  final AudioPlayer player;
  const CarPage({super.key, required this.player});

  Widget _big(IconData i, VoidCallback f, {int flex = 1}) => Expanded(flex: flex, child: InkWell(onTap: f, child: Center(child: Icon(i, size: 110, color: Colors.white))));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            Align(alignment: Alignment.topRight, child: IconButton(iconSize: 36, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded))),
            StreamBuilder<SequenceState?>(
              stream: player.sequenceStateStream,
              builder: (_, s) {
                final tag = s.data?.currentSource?.tag;
                final m = tag is MediaItem ? tag : null;
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    Text(m?.title ?? 'Nothing playing', maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                    Text(m?.artist ?? '', style: TextStyle(fontSize: 22, color: accent)),
                  ]),
                );
              },
            ),
            Expanded(
              child: StreamBuilder<bool>(
                stream: player.playingStream,
                builder: (_, s) {
                  final on = s.data ?? false;
                  return Row(children: [
                    _big(Icons.skip_previous_rounded, player.seekToPrevious),
                    _big(on ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, () => on ? player.pause() : player.play(), flex: 2),
                    _big(Icons.skip_next_rounded, player.seekToNext),
                  ]);
                },
              ),
            ),
          ]),
        ),
      );
}
