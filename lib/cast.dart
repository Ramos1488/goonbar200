import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'common.dart';
import 'web_remote.dart';

const _discoveryPort = 45454, _ctlPort = 45455, _filePort = 45456;
typedef CastHandler = Future<Map<String, dynamic>> Function(Map<String, dynamic> cmd);

/// LAN remote control. A receiver (TV / PC) listens for UDP discovery and
/// JSON commands over HTTP; a controller serves local files over HTTP.
class Cast {
  static RawDatagramSocket? _udp;
  static HttpServer? _ctl, _files;
  static final _served = <String, String>{};

  static Future<void> startReceiver(String name, CastHandler onCmd) async {
    await stopReceiver();
    final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, _discoveryPort, reuseAddress: true);
    _udp = udp;
    udp.broadcastEnabled = true;
    udp.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = udp.receive();
      if (d != null && utf8.decode(d.data, allowMalformed: true) == 'GOONBAR?') {
        udp.send(utf8.encode('GOONBAR!$name'), d.address, d.port);
      }
    });
    final srv = await HttpServer.bind(InternetAddress.anyIPv4, _ctlPort);
    _ctl = srv;
    srv.listen((r) async {
      if (r.method == 'GET') {
        try {
          final pin = r.uri.queryParameters['pin'] ?? '';
          if (webPin.isEmpty || pin != webPin) {
            r.response.statusCode = 403;
            r.response.write('Forbidden');
          } else if (r.uri.path == '/state' || r.uri.path == '/library') {
            r.response.headers.contentType = ContentType.json;
            r.response.write(jsonEncode(await onCmd({'cmd': r.uri.path.substring(1)})));
          } else {
            r.response.headers.contentType = ContentType.html;
            r.response.write(remoteHtml(pin));
          }
        } catch (_) {
          r.response.statusCode = 500;
        }
        await r.response.close();
        return;
      }
      try {
        final res = await onCmd(jsonDecode(await utf8.decodeStream(r)) as Map<String, dynamic>);
        r.response.headers.contentType = ContentType.json;
        r.response.write(jsonEncode(res));
      } catch (_) {
        r.response.statusCode = 400;
      }
      await r.response.close();
    });
  }

  static Future<void> stopReceiver() async {
    _udp?.close();
    await _ctl?.close(force: true);
    _udp = null;
    _ctl = null;
  }

  /// ip -> device name. Broadcasts to 255.255.255.255 and every /24 subnet.
  static Future<Map<String, String>> discover() async {
    final found = <String, String>{};
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    s.broadcastEnabled = true;
    s.listen((e) {
      if (e != RawSocketEvent.read) return;
      final d = s.receive();
      if (d == null) return;
      final t = utf8.decode(d.data, allowMalformed: true);
      if (t.startsWith('GOONBAR!')) found[d.address.address] = t.substring(8);
    });
    final targets = <InternetAddress>[InternetAddress('255.255.255.255')];
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        final o = a.address.split('.');
        targets.add(InternetAddress('${o[0]}.${o[1]}.${o[2]}.255'));
      }
    }
    for (var n = 0; n < 3; n++) {
      for (final t in targets) {
        try {
          s.send(utf8.encode('GOONBAR?'), t, _discoveryPort);
        } catch (_) {}
      }
      await Future.delayed(const Duration(milliseconds: 800));
    }
    s.close();
    return found;
  }

  static Future<Map<String, dynamic>> cmd(String host, Map<String, dynamic> c) async {
    final cl = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final rq = await cl.postUrl(Uri.parse('http://$host:$_ctlPort/'));
      rq.headers.contentType = ContentType.json;
      rq.write(jsonEncode(c));
      final rs = await rq.close();
      return jsonDecode(await utf8.decodeStream(rs)) as Map<String, dynamic>;
    } finally {
      cl.close(force: true);
    }
  }

  static void fire(String host, Map<String, dynamic> c) {
    cmd(host, c).catchError((_) => <String, dynamic>{});
  }

  /// Serves a local file over HTTP, returns the URL the other device should open.
  static Future<String> serve(String host, String path) async {
    _files ??= await _startFiles();
    final id = path.hashCode.toRadixString(36);
    _served[id] = path;
    final me = await _myIp(host);
    return 'http://$me:$_filePort/$id/${Uri.encodeComponent(path.split(RegExp(r'[\\/]')).last)}';
  }

  static Future<String?> localIp() async {
    String? any;
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        any ??= a.address;
        if (a.address.startsWith('192.168.') || a.address.startsWith('10.')) return a.address;
      }
    }
    return any;
  }

  static Future<String> _myIp(String host) async {
    final pre = host.substring(0, host.lastIndexOf('.'));
    String? any;
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in i.addresses) {
        any ??= a.address;
        if (a.address.startsWith(pre)) return a.address;
      }
    }
    return any ?? '127.0.0.1';
  }

  static Future<HttpServer> _startFiles() async {
    final s = await HttpServer.bind(InternetAddress.anyIPv4, _filePort);
    s.listen((r) async {
      try {
        final path = _served[r.uri.pathSegments.isEmpty ? '' : r.uri.pathSegments.first];
        if (path == null) {
          r.response.statusCode = 404;
          return await r.response.close();
        }
        final f = File(path);
        final len = await f.length();
        var start = 0, end = len - 1;
        final h = r.headers.value('range');
        final m = h == null ? null : RegExp(r'bytes=(\d*)-(\d*)').firstMatch(h);
        if (m != null) {
          if (m[1]!.isNotEmpty) start = int.parse(m[1]!);
          if (m[2]!.isNotEmpty) end = int.parse(m[2]!);
          r.response.statusCode = 206;
          r.response.headers.set('content-range', 'bytes $start-$end/$len');
        }
        r.response.headers
          ..set('accept-ranges', 'bytes')
          ..contentType = ContentType('audio', 'mpeg')
          ..contentLength = end - start + 1;
        await r.response.addStream(f.openRead(start, end + 1));
        await r.response.close();
      } catch (_) {}
    });
    return s;
  }
}
