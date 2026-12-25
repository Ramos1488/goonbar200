import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'common.dart';

final _cache = <String, List<(Duration, String)>>{};

void dropLyricsCache(String path) => _cache.remove(path);

/// Attached lyrics file, or a sibling `song.lrc` next to the audio file.
String? lyricsFile(String path) {
  try {
    final f = meta[path]?['lrc'];
    if (f != null && File(f).existsSync()) return f;
    if (path.startsWith('http')) return null;
    final guess = path.replaceFirst(RegExp(r'\.[^.\\/]+$'), '.lrc');
    return File(guess).existsSync() ? guess : null;
  } catch (_) {
    return null;
  }
}

String? lyricsRaw(String path) {
  final f = lyricsFile(path);
  return f == null ? null : utf8.decode(File(f).readAsBytesSync(), allowMalformed: true);
}

List<(Duration, String)> lyricsFor(String path) => _cache.putIfAbsent(path, () {
      final text = lyricsRaw(path);
      if (text == null) return [];
      final out = <(Duration, String)>[];
      final re = RegExp(r'\[(\d+):(\d+)(?:[.:](\d+))?\]');
      for (final line in const LineSplitter().convert(text.replaceAll('\uFEFF', ''))) {
        final ms = re.allMatches(line).toList();
        if (ms.isEmpty) continue;
        final t = line.replaceAll(re, '').replaceAll(RegExp(r'<[^>]*>'), '').trim();
        for (final m in ms) {
          final frac = (m[3] ?? '0').padRight(3, '0').substring(0, 3);
          out.add((Duration(minutes: int.parse(m[1]!), seconds: int.parse(m[2]!), milliseconds: int.parse(frac)), t));
        }
      }
      out.sort((a, b) => a.$1.compareTo(b.$1));
      return out;
    });

class LyricsLine extends StatelessWidget {
  final AudioPlayer player;
  final String? path;
  const LyricsLine({super.key, required this.player, required this.path});

  @override
  Widget build(BuildContext context) {
    final p = path;
    final ly = p == null ? <(Duration, String)>[] : lyricsFor(p);
    if (ly.isEmpty) return const SizedBox(height: 56);
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (_, s) {
        final i = ly.lastIndexWhere((e) => e.$1 <= (s.data ?? Duration.zero));
        final cur = i < 0 ? '' : ly[i].$2, next = i + 1 < ly.length ? ly[i + 1].$2 : '';
        return SizedBox(
          height: 56,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(cur, key: ValueKey(cur), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            Text(next, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          ]),
        );
      },
    );
  }
}
