import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'common.dart';

class ScTrack {
  final int id, ms;
  final String title, artist;
  final String? art, downloadUrl, streamDirect;
  final String source;
  final bool downloadable;
  ScTrack({required this.id, required this.ms, required this.title, required this.artist, this.art, this.downloadUrl, this.streamDirect, this.source = 'sc', required this.downloadable});

  factory ScTrack.fromJson(Map j) => ScTrack(
        id: (j['id'] as num).toInt(),
        ms: (j['duration'] as num?)?.toInt() ?? 0,
        title: '${j['title']}',
        artist: '${(j['user'] as Map?)?['username'] ?? ''}',
        art: (j['artwork_url'] as String?)?.replaceFirst('-large', '-t500x500'),
        downloadable: j['downloadable'] == true,
        downloadUrl: j['download_url'] as String?,
      );
}

/// Official SoundCloud API client (client-credentials flow, your own app keys).
class SC {
  static String? _token;
  static DateTime _exp = DateTime(2000);

  static void reset() => _token = null;

  static Future<String> _auth() async {
    if (_token != null && DateTime.now().isBefore(_exp)) return _token!;
    if (scId.isEmpty || scSecret.isEmpty) throw 'Add your SoundCloud Client ID and secret in Settings.';
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final rq = await c.postUrl(Uri.parse('https://secure.soundcloud.com/oauth/token'));
      rq.headers.set('Authorization', 'Basic ${base64.encode(utf8.encode('$scId:$scSecret'))}');
      rq.headers.set('Accept', 'application/json; charset=utf-8');
      rq.headers.contentType = ContentType('application', 'x-www-form-urlencoded');
      rq.write('grant_type=client_credentials');
      final rs = await rq.close();
      final body = await utf8.decodeStream(rs);
      if (rs.statusCode != 200) throw 'SoundCloud sign-in failed (${rs.statusCode}). Check your Client ID and secret.';
      final j = jsonDecode(body) as Map;
      _token = j['access_token'] as String;
      _exp = DateTime.now().add(Duration(seconds: ((j['expires_in'] as num?)?.toInt() ?? 3600) - 60));
      return _token!;
    } finally {
      c.close(force: true);
    }
  }

  static Future<dynamic> _json(String url) async {
    final t = await _auth();
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final rq = await c.getUrl(Uri.parse(url));
      rq.headers.set('Authorization', 'Bearer $t');
      rq.headers.set('Accept', 'application/json; charset=utf-8');
      final rs = await rq.close();
      final body = await utf8.decodeStream(rs);
      if (rs.statusCode != 200) throw 'SoundCloud error ${rs.statusCode}';
      return jsonDecode(body);
    } finally {
      c.close(force: true);
    }
  }

  static Future<List<ScTrack>> search(String q) async {
    final r = await _json('https://api.soundcloud.com/tracks?q=${Uri.encodeQueryComponent(q)}&limit=25&access=playable');
    return [for (final j in (r as List).cast<Map>()) ScTrack.fromJson(j)];
  }

  static Future<String> streamUrl(int id) async {
    final r = await _json('https://api.soundcloud.com/tracks/$id/streams') as Map;
    final u = r['http_mp3_128_url'] ?? r['hls_mp3_128_url'];
    if (u == null) throw 'No stream available for this track';
    return u as String;
  }

  /// Saves a track for offline listening. Only works when the uploader enabled downloads.
  static Future<String> download(ScTrack t) async {
    if (!t.downloadable || t.downloadUrl == null) throw 'The uploader has not enabled downloads for this track';
    final token = await _auth();
    var url = t.downloadUrl!;
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      for (var hop = 0; hop < 5; hop++) {
        final rq = await c.getUrl(Uri.parse(url));
        rq.followRedirects = false;
        if (hop == 0) rq.headers.set('Authorization', 'Bearer $token');
        final rs = await rq.close();
        if (rs.isRedirect) {
          url = Uri.parse(url).resolve(rs.headers.value('location')!).toString();
          await rs.drain();
          continue;
        }
        if (rs.statusCode != 200) throw 'Download failed (${rs.statusCode})';
        final st = rs.headers.contentType?.subType ?? '';
        final ext = st.contains('wav') ? 'wav' : st.contains('flac') ? 'flac' : (st.contains('mp4') || st.contains('m4a')) ? 'm4a' : 'mp3';
        final f = File('$docsDir/offline/${t.id}.$ext');
        await f.create(recursive: true);
        await rs.pipe(f.openWrite());
        return f.path;
      }
      throw 'Too many redirects';
    } finally {
      c.close(force: true);
    }
  }

  static Future<String?> saveArt(ScTrack t) async {
    if (t.art == null || docsDir == null) return null;
    try {
      final f = File('$docsDir/covers/sc_${t.id}.jpg');
      await f.create(recursive: true);
      final c = HttpClient();
      final rs = await (await c.getUrl(Uri.parse(t.art!))).close();
      await rs.pipe(f.openWrite());
      c.close();
      return f.path;
    } catch (_) {
      return null;
    }
  }
}

/// Jamendo: free music under open licences, downloads allowed where the artist permits.
class Jamendo {
  static Future<List<ScTrack>> search(String q) async {
    final id = kv['jmId'] ?? '';
    if (id.isEmpty) throw 'Add your Jamendo Client ID in Settings.';
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final rs = await (await c.getUrl(Uri.parse('https://api.jamendo.com/v3.0/tracks/?client_id=$id&format=json&limit=25&audiodlformat=mp32&search=${Uri.encodeQueryComponent(q)}'))).close();
      final j = jsonDecode(await utf8.decodeStream(rs)) as Map;
      final res = (j['results'] as List?) ?? [];
      final h = j['headers'] as Map?;
      if (rs.statusCode != 200 || h?['status'] == 'failed') throw 'Jamendo: ${h?['error_message'] ?? rs.statusCode}';
      return [
        for (final e in res.cast<Map>())
          ScTrack(
            id: int.parse('${e['id']}'),
            ms: ((e['duration'] as num?)?.toInt() ?? 0) * 1000,
            title: '${e['name']}',
            artist: '${e['artist_name']}',
            art: e['image'] as String?,
            streamDirect: e['audio'] as String?,
            downloadUrl: e['audiodownload'] as String?,
            downloadable: e['audiodownload_allowed'] == true,
            source: 'jamendo',
          )
      ];
    } finally {
      c.close(force: true);
    }
  }

  static Future<String> download(ScTrack t) async {
    if (!t.downloadable || t.downloadUrl == null) throw 'Downloads are not allowed for this track';
    final c = HttpClient();
    try {
      final rs = await (await c.getUrl(Uri.parse(t.downloadUrl!))).close();
      if (rs.statusCode != 200) throw 'Download failed (${rs.statusCode})';
      final f = File('$docsDir/offline/jm_${t.id}.mp3');
      await f.create(recursive: true);
      await rs.pipe(f.openWrite());
      return f.path;
    } finally {
      c.close();
    }
  }
}

class SoundCloudPage extends StatefulWidget {
  final Future<void> Function(ScTrack) onPlay;
  final Future<bool> Function(ScTrack) onSave;
  final Future<List<ScTrack>> Function(String) search;
  final String hint;
  const SoundCloudPage({super.key, required this.onPlay, required this.onSave, required this.search, required this.hint});

  @override
  State<SoundCloudPage> createState() => _SoundCloudPageState();
}

class _SoundCloudPageState extends State<SoundCloudPage> {
  final c = TextEditingController();
  List<ScTrack> results = [];
  bool busy = false;
  String? error;
  final saved = <int>{}, saving = <int>{};

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final r = await widget.search(q.trim());
      if (mounted) setState(() => results = r);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: TextField(
          controller: c,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: const InputDecoration(hintText: widget.hint, border: InputBorder.none),
        ),
        actions: [IconButton(onPressed: () => _search(c.text), icon: const Icon(Icons.search_rounded))],
      ),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54))))
              : results.isEmpty
                  ? const Center(child: Text('Search for a track 🔎', style: TextStyle(color: Colors.white54)))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final t = results[i];
                        final isSaved = saved.contains(t.id), isSaving = saving.contains(t.id);
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: t.art == null
                                  ? const Icon(Icons.music_note_rounded)
                                  : Image.network(t.art!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.music_note_rounded)),
                            ),
                          ),
                          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${t.artist} · ${fmt(Duration(milliseconds: t.ms))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38)),
                          onTap: () => widget.onPlay(t),
                          trailing: isSaving
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                              : IconButton(
                                  tooltip: t.downloadable ? 'Save for offline' : 'The uploader has not enabled downloads',
                                  icon: Icon(isSaved ? Icons.check_circle_rounded : t.downloadable ? Icons.download_rounded : Icons.lock_outline_rounded, color: isSaved ? accent : null),
                                  onPressed: t.downloadable && !isSaved
                                      ? () async {
                                          setState(() => saving.add(t.id));
                                          final ok = await widget.onSave(t);
                                          if (!mounted) return;
                                          setState(() {
                                            saving.remove(t.id);
                                            if (ok) saved.add(t.id);
                                          });
                                        }
                                      : null,
                                ),
                        );
                      },
                    ),
    );
  }
}
