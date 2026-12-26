import 'dart:convert';
import 'dart:io';

import 'common.dart';
import 'lyrics.dart';

/// Looks up synced lyrics on LRCLIB (free, open) and attaches them to the track.
Future<bool> fetchLyrics(String path, {Duration? dur}) async {
  if (lyricsFile(path) != null) return true;
  final t = title(path), a = artistOf(path);
  if (docsDir == null || (t.isEmpty && a.isEmpty)) return false;
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    Future<dynamic> get(String u) async {
      final rq = await c.getUrl(Uri.parse(u));
      rq.headers.set('User-Agent', 'GoonBar200 (github.com/Ramos1488/goonbar200)');
      final rs = await rq.close();
      final b = await utf8.decodeStream(rs);
      return rs.statusCode == 200 ? jsonDecode(b) : null;
    }

    final q = 'track_name=${Uri.encodeQueryComponent(t)}&artist_name=${Uri.encodeQueryComponent(a)}';
    final r = await get('https://lrclib.net/api/get?$q${dur != null ? '&duration=${dur.inSeconds}' : ''}');
    String? lrc = r is Map ? r['syncedLyrics'] as String? : null;
    if (lrc == null) {
      final s = await get('https://lrclib.net/api/search?$q');
      if (s is List) {
        for (final e in s) {
          if (e is Map && e['syncedLyrics'] is String) {
            lrc = e['syncedLyrics'] as String;
            break;
          }
        }
      }
    }
    if (lrc == null || lrc.trim().isEmpty) return false;
    final f = File('$docsDir/lyrics/${path.hashCode.toRadixString(36)}.lrc');
    await f.create(recursive: true);
    await f.writeAsString(lrc);
    meta[path] = {...?meta[path], 'lrc': f.path};
    dropLyricsCache(path);
    metaTick.value++;
    return true;
  } catch (e) {
    dlog('lrclib: $e');
    return false;
  } finally {
    c.close(force: true);
  }
}
