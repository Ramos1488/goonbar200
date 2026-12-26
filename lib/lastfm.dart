import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'common.dart';

/// Minimal Last.fm client: mobile login, now playing, scrobble.
class Lfm {
  static String get key => kv['lfmKey'] ?? '';
  static String get secret => kv['lfmSecret'] ?? '';
  static String get session => kv['lfmSession'] ?? '';
  static bool get ready => key.isNotEmpty && secret.isNotEmpty && session.isNotEmpty;

  static Future<Map> _call(Map<String, String> p) async {
    final params = {...p, 'api_key': key};
    final keys = params.keys.toList()..sort();
    params['api_sig'] = md5.convert(utf8.encode(keys.map((k) => '$k${params[k]}').join() + secret)).toString();
    params['format'] = 'json';
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final rq = await c.postUrl(Uri.parse('https://ws.audioscrobbler.com/2.0/'));
      rq.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
      rq.write(params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&'));
      return jsonDecode(await utf8.decodeStream(await rq.close())) as Map;
    } finally {
      c.close(force: true);
    }
  }

  static Future<String> login(String user, String pass) async {
    if (key.isEmpty || secret.isEmpty) return 'Enter the Last.fm API key and secret first.';
    try {
      final r = await _call({'method': 'auth.getMobileSession', 'username': user, 'password': pass});
      final s = (r['session'] as Map?)?['key'] as String?;
      if (s == null) return 'Last.fm: ${r['message'] ?? 'login failed'}';
      kv['lfmSession'] = s;
      await saveLook();
      return 'Last.fm connected ✓';
    } catch (e) {
      return 'Last.fm error: $e';
    }
  }

  static Future<void> nowPlaying(String artist, String track) async {
    if (!ready) return;
    try {
      await _call({'method': 'track.updateNowPlaying', 'artist': artist, 'track': track, 'sk': session});
    } catch (e) {
      dlog('lastfm: $e');
    }
  }

  static Future<void> scrobble(String artist, String track) async {
    if (!ready) return;
    try {
      final r = await _call({
        'method': 'track.scrobble',
        'artist[0]': artist,
        'track[0]': track,
        'timestamp[0]': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
        'sk': session,
      });
      dlog('scrobble: ${r['scrobbles'] != null ? 'ok' : r}');
    } catch (e) {
      dlog('lastfm: $e');
    }
  }
}
