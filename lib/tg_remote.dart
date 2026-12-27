import 'dart:convert';
import 'dart:io';

import 'common.dart';

/// Control the player from your own Telegram bot (long polling, only your chat ID is obeyed).
class TgRemote {
  static bool _on = false;

  static Future<void> _send(String tok, String chat, String text) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final rq = await c.getUrl(Uri.parse('https://api.telegram.org/bot$tok/sendMessage?chat_id=$chat&text=${Uri.encodeQueryComponent(text)}'));
      await (await rq.close()).drain();
    } catch (_) {
    } finally {
      c.close(force: true);
    }
  }

  static Future<void> start(Future<String> Function(String) handle) async {
    if (_on) return;
    _on = true;
    var offset = 0;
    while (kv['tgRemote'] == '1') {
      final tok = kv['tgToken'] ?? '', chat = kv['tgChat'] ?? '';
      if (tok.isEmpty || chat.isEmpty) {
        await Future.delayed(const Duration(seconds: 5));
        continue;
      }
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final rs = await (await c.getUrl(Uri.parse('https://api.telegram.org/bot$tok/getUpdates?timeout=25&offset=$offset'))).close();
        final j = jsonDecode(await utf8.decodeStream(rs)) as Map;
        for (final u in (j['result'] as List? ?? [])) {
          offset = (u['update_id'] as int) + 1;
          final m = u['message'] as Map?;
          if (m == null || '${(m['chat'] as Map)['id']}' != chat) continue;
          await _send(tok, chat, await handle('${m['text'] ?? ''}'));
        }
      } catch (e) {
        dlog('tg remote: $e');
        await Future.delayed(const Duration(seconds: 5));
      } finally {
        c.close(force: true);
      }
    }
    _on = false;
  }
}
