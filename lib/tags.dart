import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

import 'common.dart';

/// Fills title / artist / cover from the file's tags (never overwrites what the user set).
Future<void> readTags(String path) async {
  final m = Map<String, String>.from(meta[path] ?? {});
  try {
    final md = readMetadata(File(path), getImage: true);
    final t = (md.title ?? '').trim(), a = (md.artist ?? '').trim();
    if (t.isNotEmpty) m.putIfAbsent('title', () => t);
    if (a.isNotEmpty) m.putIfAbsent('artist', () => a);
    if (!m.containsKey('cover') && md.pictures.isNotEmpty && docsDir != null) {
      final f = File('$docsDir/covers/${path.hashCode.toRadixString(36)}.jpg');
      await f.create(recursive: true);
      await f.writeAsBytes(md.pictures.first.bytes);
      m['cover'] = f.path;
    }
  } catch (_) {}
  meta[path] = m;
}
