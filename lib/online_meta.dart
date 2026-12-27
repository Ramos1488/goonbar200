import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'common.dart';

/// Fills a missing artist and cover from MusicBrainz + Cover Art Archive.
Future<bool> fetchOnlineMeta(String path) async {
  final t = title(path), a = artistOf(path);
  if (t.isEmpty || docsDir == null) return false;
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    Future<dynamic> get(String u) async {
      final rq = await c.getUrl(Uri.parse(u));
      rq.headers.set('User-Agent', 'GoonBar200 (github.com/Ramos1488/goonbar200)');
      final rs = await rq.close();
      final b = await utf8.decodeStream(rs);
      return rs.statusCode == 200 ? jsonDecode(b) : null;
    }

    final q = Uri.encodeQueryComponent('recording:"$t"${a.isEmpty ? '' : ' AND artist:"$a"'}');
    final r = await get('https://musicbrainz.org/ws/2/recording/?query=$q&fmt=json&limit=3');
    final recs = (r is Map ? r['recordings'] : null) as List?;
    if (recs == null || recs.isEmpty) return false;
    final rec = recs.first as Map;
    final m = Map<String, String>.from(meta[path] ?? {});
    final ac = rec['artist-credit'];
    if (a.isEmpty && ac is List && ac.isNotEmpty && ac.first is Map && (ac.first as Map)['name'] is String) {
      m['artist'] = (ac.first as Map)['name'] as String;
    }
    if (m['cover'] == null) {
      for (final rel in ((rec['releases'] as List?) ?? [])) {
        final id = (rel as Map)['id'];
        final rs = await (await c.getUrl(Uri.parse('https://coverartarchive.org/release/$id/front-500'))).close();
        if (rs.statusCode == 200) {
          final img = File('$docsDir/covers/mb_$id.jpg');
          await img.create(recursive: true);
          await rs.pipe(img.openWrite());
          m['cover'] = img.path;
          break;
        }
        await rs.drain();
      }
    }
    meta[path] = m;
    metaTick.value++;
    return m['cover'] != null || m['artist'] != null;
  } catch (e) {
    dlog('musicbrainz: $e');
    return false;
  } finally {
    c.close(force: true);
  }
}

class DuplicatesPage extends StatefulWidget {
  final List<String> Function() library;
  final Future<void> Function(String) onRemove;
  const DuplicatesPage({super.key, required this.library, required this.onRemove});

  @override
  State<DuplicatesPage> createState() => _DuplicatesState();
}

class _DuplicatesState extends State<DuplicatesPage> {
  @override
  Widget build(BuildContext context) {
    final groups = <String, List<String>>{};
    for (final f in widget.library()) {
      groups.putIfAbsent('${title(f).toLowerCase().trim()}|${artistOf(f).toLowerCase().trim()}', () => []).add(f);
    }
    final dup = groups.values.where((l) => l.length > 1).toList();
    return Scaffold(
      appBar: AppBar(title: Text('Duplicates · ${dup.length}'), backgroundColor: Colors.transparent),
      body: dup.isEmpty
          ? const Center(child: Text('No duplicates found 🎉', style: TextStyle(color: Colors.white54)))
          : ListView(children: [
              for (final g in dup) ...[
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(title(g.first), style: TextStyle(color: accent, fontWeight: FontWeight.w800))),
                for (final f in g)
                  ListTile(
                    dense: true,
                    title: Text(f.split(RegExp(r'[\\/]')).last, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(f, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    trailing: IconButton(
                      tooltip: 'Remove from library (file stays on disk)',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        await widget.onRemove(f);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
              ],
            ]),
    );
  }
}
