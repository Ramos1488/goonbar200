import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

final accentN = ValueNotifier<Color>(const Color(0xFFB4FF3C));
final bgN = ValueNotifier<int>(0);
final eqN = ValueNotifier<bool>(true);
final spinN = ValueNotifier<bool>(true);
const appVersion = String.fromEnvironment('VERSION', defaultValue: 'dev');
final eqFx = AndroidEqualizer();
final loudFx = AndroidLoudnessEnhancer();
Set<String> fav = {};
String? docsDir;
Timer? sleepTimer;

String verdict(int s) => s < 600
    ? 'NPC, just warming up'
    : s < 3600
        ? 'Casual listener'
        : s < 36000
            ? 'Certified Sigma 🗿'
            : s < 180000
                ? 'Ear-gasm enjoyer 🔥'
                : 'Final Boss of Music 👑';

double userVol = 1.0;
Map<String, String> kv = {};
List<String> watched = [];
Map<String, int> artistPlays = {};
Map<String, int> playCount = {};
String get webPin => kv['webPin'] ?? '';
final glassN = ValueNotifier<bool>(false);
final fpsN = ValueNotifier<bool>(false);
final slowN = ValueNotifier<double>(1);
final textN = ValueNotifier<double>(1);
final filterN = ValueNotifier<int>(0);
final mirrorN = ValueNotifier<bool>(false);
final devN = ValueNotifier<bool>(false);
final rainbowN = ValueNotifier<bool>(false);
final shakeN = ValueNotifier<int>(0);
final discoN = ValueNotifier<bool>(false);
final crtN = ValueNotifier<bool>(false);
final drunkN = ValueNotifier<bool>(false);
final flipN = ValueNotifier<bool>(false);
final tapFxN = ValueNotifier<bool>(false);
AudioPlayer? gPlayer;
final autoLyN = ValueNotifier<bool>(true);
final fadeN = ValueNotifier<int>(0);
final logs = <String>[];
void dlog(String s) {
  logs.add('${DateTime.now().toIso8601String().substring(11, 19)}  $s');
  if (logs.length > 300) logs.removeAt(0);
}

String discordId = '';
String scId = '', scSecret = '';
final metaTick = ValueNotifier<int>(0);
final playerN = ValueNotifier<int>(0); // 0 = Vinyl, 1 = Card

Color get accent => accentN.value;
Color get bg => bgs[bgN.value].$2;
Color get bar => glassN.value ? Color.alphaBlend(Colors.white.withValues(alpha: .10), bgs[bgN.value].$2).withValues(alpha: .78) : bgs[bgN.value].$3;

const bgs = [
  ('Dark', Color(0xFF0B0B0F), Color(0xFF15151B)),
  ('AMOLED', Color(0xFF000000), Color(0xFF0D0D0D)),
  ('Midnight', Color(0xFF0A0F1E), Color(0xFF121A30)),
  ('Mocha', Color(0xFF120D0B), Color(0xFF1E1613)),
];
const accents = [0xFFB4FF3C, 0xFFFF4D8D, 0xFF4DD2FF, 0xFFFFB020, 0xFFA855F7, 0xFFFF5A36, 0xFF2EE6A6, 0xFFFFFFFF];

Future<void> loadLook() async {
  final sp = await SharedPreferences.getInstance();
  accentN.value = Color(sp.getInt('accent') ?? 0xFFB4FF3C);
  bgN.value = (sp.getInt('bg') ?? 0).clamp(0, bgs.length - 1);
  playerN.value = sp.getInt('ps') ?? 0;
  discordId = sp.getString('discordId') ?? '';
  scId = sp.getString('scId') ?? '';
  scSecret = sp.getString('scSecret') ?? '';
  kv = Map<String, String>.from(jsonDecode(sp.getString('kv') ?? '{}'));
  watched = List<String>.from(jsonDecode(sp.getString('folders') ?? '[]'));
  artistPlays = Map<String, int>.from(jsonDecode(sp.getString('topArtists') ?? '{}'));
  glassN.value = sp.getBool('glass') ?? false;
  fpsN.value = sp.getBool('fps') ?? false;
  slowN.value = sp.getDouble('slow') ?? 1;
  textN.value = sp.getDouble('textScale') ?? 1;
  filterN.value = sp.getInt('filter') ?? 0;
  mirrorN.value = sp.getBool('mirror') ?? false;
  devN.value = sp.getBool('dev') ?? false;
  autoLyN.value = sp.getBool('autoLy') ?? true;
  fadeN.value = sp.getInt('fade') ?? 0;
  playCount = Map<String, int>.from(jsonDecode(sp.getString('pc') ?? '{}'));
  eqN.value = sp.getBool('eq') ?? true;
  spinN.value = sp.getBool('spin') ?? true;
}

Future<void> saveLook() async {
  final sp = await SharedPreferences.getInstance();
  await sp.setInt('accent', accent.toARGB32());
  await sp.setInt('bg', bgN.value);
  await sp.setInt('ps', playerN.value);
  await sp.setString('discordId', discordId);
  await sp.setString('scId', scId);
  await sp.setString('scSecret', scSecret);
  await sp.setString('kv', jsonEncode(kv));
  await sp.setString('folders', jsonEncode(watched));
  await sp.setBool('glass', glassN.value);
  await sp.setBool('fps', fpsN.value);
  await sp.setDouble('slow', slowN.value);
  await sp.setDouble('textScale', textN.value);
  await sp.setInt('filter', filterN.value);
  await sp.setBool('mirror', mirrorN.value);
  await sp.setBool('dev', devN.value);
  await sp.setBool('autoLy', autoLyN.value);
  await sp.setInt('fade', fadeN.value);
  await sp.setString('pc', jsonEncode(playCount));
  await sp.setBool('eq', eqN.value);
  await sp.setBool('spin', spinN.value);
}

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

Widget coverBox(String path, double size, bool current, {String? cover, double? radius}) {
  final c = cover ?? coverOf(path);
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius ?? size / 4),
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
