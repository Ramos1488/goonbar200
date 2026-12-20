import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

const accent = Color(0xFFB4FF3C);

/// path -> {title, artist, cover}
Map<String, Map<String, String>> meta = {};

String title(String path) =>
    meta[path]?['title'] ?? p.basenameWithoutExtension(path);
String artistOf(String path) => meta[path]?['artist'] ?? '';
String? coverOf(String path) => meta[path]?['cover'];

String fmt(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '${d.inMinutes}:$s';
}

Widget coverBox(String path, double size, bool current, {String? cover}) {
  final c = cover ?? coverOf(path);
  return ClipRRect(
    borderRadius: BorderRadius.circular(size / 4),
    child: Container(
      width: size,
      height: size,
      color: const Color(0xFF1C1C24),
      child: c != null && File(c).existsSync()
          ? Image.file(File(c), fit: BoxFit.cover, cacheWidth: (size * 3).toInt())
          : Icon(current ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
              color: current ? accent : Colors.white38, size: size / 2),
    ),
  );
}
