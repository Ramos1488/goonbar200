import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import 'common.dart';

const _api = 'https://api.github.com/repos/Ramos1488/goonbar200/releases/latest';

bool _newer(String tag) {
  List<int> parts(String s) => s.replaceAll(RegExp(r'[^0-9.]'), '').split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final a = parts(tag), b = parts(appVersion);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

Future<void> checkUpdate(BuildContext context, {bool manual = false}) async {
  void say(String t) {
    if (manual && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  if (appVersion == 'dev') return say('Dev build, updates are off');
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    final rq = await c.getUrl(Uri.parse(_api));
    rq.headers.set('User-Agent', 'GoonBar200');
    final j = jsonDecode(await utf8.decodeStream(await rq.close())) as Map<String, dynamic>;
    c.close();
    final tag = j['tag_name'] as String;
    if (!_newer(tag)) return say('You are on the latest version 🗿');
    final ext = Platform.isAndroid ? '.apk' : '.zip';
    final a = (j['assets'] as List).cast<Map>().where((x) => (x['name'] as String).endsWith(ext)).toList();
    if (a.isEmpty || !context.mounted) return;
    final url = a.first['browser_download_url'] as String;
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Update $tag available'),
        content: const Text('Install it over the current version, no uninstall needed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Update')),
        ],
      ),
    );
    if (go != true) return;
    if (Platform.isAndroid) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Downloading update…')));
      final f = File('${Directory.systemTemp.path}/GoonBar200-update.apk');
      final d = HttpClient();
      final rs = await (await d.getUrl(Uri.parse(url))).close();
      await rs.pipe(f.openWrite());
      d.close();
      await OpenFilex.open(f.path, type: 'application/vnd.android.package-archive');
    } else {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Downloading update… the app will restart')));
      final exe = Platform.resolvedExecutable;
      final dir = File(exe).parent.path;
      final zip = '${Directory.systemTemp.path}\\GoonBar200-update.zip';
      final d = HttpClient();
      final rs = await (await d.getUrl(Uri.parse(url))).close();
      await rs.pipe(File(zip).openWrite());
      d.close();
      final bat = File('${Directory.systemTemp.path}\\goonbar-update.bat');
      await bat.writeAsString('@echo off\r\ntimeout /t 2 /nobreak >nul\r\npowershell -NoProfile -Command "Expand-Archive -Force \'$zip\' \'$dir\'"\r\nstart "" "$exe"\r\n');
      await Process.start('cmd', ['/c', bat.path], mode: ProcessStartMode.detached);
      exit(0);
    }
  } catch (e) {
    dlog('update: $e');
    say('Could not check for updates');
  }
}
