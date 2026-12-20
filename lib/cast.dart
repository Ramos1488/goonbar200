import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _discoveryPort = 45454, _ctlPort = 45455, _filePort = 45456;

/// Local-network casting: TV runs a receiver, phone discovers it by UDP
/// broadcast, serves the file over HTTP and tells the TV to play the URL.
class Cast {
  static RawDatagramSocket? _udp;
  static HttpServer? _ctl, _files;
  static final _served = <String, String>{};

  static Future<void> startReceiver(
      String name, void Function(String url, String title, String artist) onPlay) async {
    await stopReceiver();
    final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, _discoveryPort, reuseAddress: true);
    _udp = udp;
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
      try {
        final b = jsonDecode(await utf8.decodeStream(r)) as Map;
        onPlay(b['url'], b['title'] ?? '', b['artist'] ?? '');
        r.response.statusCode = 200;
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

  /// ip -> device name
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
    s.send(utf8.encode('GOONBAR?'), InternetAddress('255.255.255.255'), _discoveryPort);
    await Future.delayed(const Duration(seconds: 2));
    s.close();
    return found;
  }

  static Future<void> send(String host, String path, String title, String artist) async {
    _files ??= await _startFiles();
    final id = path.hashCode.toRadixString(36);
    _served[id] = path;
    final me = await _myIp(host);
    final name = Uri.encodeComponent(path.split(RegExp(r'[\\/]')).last);
    final c = HttpClient();
    final rq = await c.postUrl(Uri.parse('http://$host:$_ctlPort/'));
    rq.headers.contentType = ContentType.json;
    rq.write(jsonEncode({'url': 'http://$me:$_filePort/$id/$name', 'title': title, 'artist': artist}));
    await (await rq.close()).drain();
    c.close();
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
