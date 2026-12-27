import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Picks a vivid dominant colour from a cover image (used for "accent from cover").
Future<Color?> coverColor(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 24);
    final img = (await codec.getNextFrame()).image;
    final d = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (d == null) return null;
    final buckets = List<double>.filled(12, 0);
    for (var i = 0; i + 3 < d.lengthInBytes; i += 4) {
      final h = HSVColor.fromColor(Color.fromARGB(255, d.getUint8(i), d.getUint8(i + 1), d.getUint8(i + 2)));
      buckets[(h.hue / 30).floor() % 12] += h.saturation * h.value;
    }
    var best = 0;
    for (var i = 1; i < 12; i++) {
      if (buckets[i] > buckets[best]) best = i;
    }
    if (buckets[best] < 1) return null;
    return HSVColor.fromAHSV(1, best * 30 + 15, .75, 1).toColor();
  } catch (_) {
    return null;
  }
}
