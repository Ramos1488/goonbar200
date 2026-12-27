import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'common.dart';

/// "Wrapped" summary card you can save as an image.
class WrappedPage extends StatefulWidget {
  final int sec, plays, lib;
  const WrappedPage({super.key, required this.sec, required this.plays, required this.lib});

  @override
  State<WrappedPage> createState() => _WrappedState();
}

class _WrappedState extends State<WrappedPage> {
  final key = GlobalKey();

  Future<void> _save() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final p = await FilePicker.platform.saveFile(fileName: 'goonbar-wrapped.png', bytes: bytes);
    if (p != null && !Platform.isAndroid && !Platform.isIOS) await File(p).writeAsBytes(bytes);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(p == null ? 'Cancelled' : 'Saved 🖼')));
  }

  Text _t(String s, double size, {bool bold = false, Color c = Colors.white}) =>
      Text(s, style: TextStyle(fontSize: size, color: c, fontWeight: bold ? FontWeight.w800 : FontWeight.w500));

  @override
  Widget build(BuildContext context) {
    final artists = artistPlays.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final tracks = playCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final hsv = HSVColor.fromColor(accent);
    return Scaffold(
      appBar: AppBar(title: const Text('Your Wrapped'), backgroundColor: Colors.transparent),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            RepaintBoundary(
              key: key,
              child: Container(
                width: 340,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [accent.withValues(alpha: .9), hsv.withHue((hsv.hue + 70) % 360).toColor().withValues(alpha: .7), const Color(0xFF0B0B0F)]),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _t('GoonBar200', 14, c: Colors.black87),
                  _t('WRAPPED', 34, bold: true, c: Colors.black),
                  const SizedBox(height: 20),
                  _t('${widget.sec ~/ 3600}h ${widget.sec % 3600 ~/ 60}m', 56, bold: true),
                  _t('of music · ${widget.plays} tracks · ${widget.lib} in library', 13),
                  const SizedBox(height: 4),
                  _t(verdict(widget.sec), 15, bold: true),
                  const SizedBox(height: 20),
                  _t('TOP ARTISTS', 12, bold: true, c: Colors.black87),
                  for (final e in artists.take(5)) _t('${e.key} · ${e.value}', 15),
                  const SizedBox(height: 14),
                  _t('TOP TRACKS', 12, bold: true, c: Colors.black87),
                  for (final e in tracks.take(5)) _t('${title(e.key)} · ${e.value}', 15),
                  const SizedBox(height: 18),
                  _t('sigma since 2026 🗿', 12, c: Colors.white70),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_alt_rounded), label: const Text('Save as image')),
          ]),
        ),
      ),
    );
  }
}
