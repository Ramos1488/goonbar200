import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'common.dart';

const audioExt = {'mp3', 'flac', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'wma'};

Future<bool> ensureAudioPermission() async {
  if (!Platform.isAndroid) return true;
  final s = await [Permission.audio, Permission.storage].request();
  return (s[Permission.audio]?.isGranted ?? false) || (s[Permission.storage]?.isGranted ?? false);
}

Future<List<String>> scanFolder(String dir) async {
  final out = <String>[];
  try {
    await for (final e in Directory(dir).list(recursive: true, followLinks: false)) {
      if (e is File && audioExt.contains(e.path.split('.').last.toLowerCase())) out.add(e.path);
    }
  } catch (e) {
    dlog('scan $dir: $e');
  }
  return out;
}

String m3uText(List<String> files) => '#EXTM3U\n${files.map((f) => '#EXTINF:-1,${title(f)}\n$f').join('\n')}\n';

List<String> parseM3u(String path) {
  try {
    return [
      for (final l in const LineSplitter().convert(utf8.decode(File(path).readAsBytesSync(), allowMalformed: true)))
        if (l.trim().isNotEmpty && !l.startsWith('#') && File(l.trim()).existsSync()) l.trim()
    ];
  } catch (_) {
    return [];
  }
}

Future<String> saveText(String name, String text) async {
  final bytes = Uint8List.fromList(utf8.encode(text));
  try {
    final p = await FilePicker.platform.saveFile(fileName: name, bytes: bytes);
    if (p == null) return 'Cancelled';
    if (!Platform.isAndroid && !Platform.isIOS) await File(p).writeAsBytes(bytes);
    return 'Saved 💾';
  } catch (e) {
    return 'Could not save: $e';
  }
}

Future<String> backupJson() async {
  final sp = await SharedPreferences.getInstance();
  return jsonEncode({'app': 'GoonBar200', 'version': appVersion, 'prefs': {for (final k in sp.getKeys()) k: sp.get(k)}});
}

Future<String> restoreBackup() async {
  final r = await FilePicker.platform.pickFiles(type: FileType.any);
  final p = r?.files.single.path;
  if (p == null) return 'Cancelled';
  try {
    final prefs = (jsonDecode(await File(p).readAsString()) as Map)['prefs'] as Map;
    final sp = await SharedPreferences.getInstance();
    for (final e in prefs.entries) {
      final k = e.key as String, v = e.value;
      if (v is String) {
        await sp.setString(k, v);
      } else if (v is bool) {
        await sp.setBool(k, v);
      } else if (v is int) {
        await sp.setInt(k, v);
      } else if (v is double) {
        await sp.setDouble(k, v);
      } else if (v is List) {
        await sp.setStringList(k, v.cast<String>());
      }
    }
    return 'Restored ✓';
  } catch (_) {
    return 'That is not a valid backup file 🗿';
  }
}

Future<String> sendToTelegram(String path) async {
  final tok = kv['tgToken'] ?? '', chat = kv['tgChat'] ?? '';
  if (tok.isEmpty || chat.isEmpty) return 'Add your bot token and chat ID in Settings.';
  final f = File(path);
  if (!f.existsSync()) return 'Only saved files can be sent.';
  if (f.lengthSync() > 49 * 1024 * 1024) return 'File is over 50 MB (Telegram bot limit).';
  final b = '----gb${DateTime.now().microsecondsSinceEpoch}';
  String field(String n, String v) => '--$b\r\nContent-Disposition: form-data; name="$n"\r\n\r\n$v\r\n';
  final name = path.split(RegExp(r'[\\/]')).last.replaceAll('"', '');
  final head = utf8.encode(field('chat_id', chat) +
      field('title', title(path)) +
      (artistOf(path).isEmpty ? '' : field('performer', artistOf(path))) +
      '--$b\r\nContent-Disposition: form-data; name="audio"; filename="$name"\r\nContent-Type: application/octet-stream\r\n\r\n');
  final tail = utf8.encode('\r\n--$b--\r\n');
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final rq = await c.postUrl(Uri.parse('https://api.telegram.org/bot$tok/sendAudio'));
    rq.headers.contentType = ContentType('multipart', 'form-data', parameters: {'boundary': b});
    rq.contentLength = head.length + f.lengthSync() + tail.length;
    rq.add(head);
    await rq.addStream(f.openRead());
    rq.add(tail);
    final j = jsonDecode(await utf8.decodeStream(await rq.close())) as Map;
    return j['ok'] == true ? 'Sent to Telegram ✈️' : 'Telegram: ${j['description']}';
  } catch (e) {
    return 'Telegram error: $e';
  } finally {
    c.close(force: true);
  }
}
