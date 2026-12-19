import 'package:flutter_discord_rpc/flutter_discord_rpc.dart';

class Discord {
  static Future<void> init(String appId) async {
    try {
      await FlutterDiscordRPC.initialize(appId);
      FlutterDiscordRPC.instance.connect();
    } catch (_) {}
  }

  static void clear() {
    try {
      FlutterDiscordRPC.instance.clearActivity();
    } catch (_) {}
  }

  static void set(String track, int start, int end) {
    try {
      FlutterDiscordRPC.instance.setActivity(
        activity: RPCActivity(
          details: track,
          state: 'Listening on GoonBar200',
          assets: const RPCAssets(largeImage: 'logo', largeText: 'GoonBar200'),
          timestamps: RPCTimestamps(start: start, end: end),
        ),
      );
    } catch (_) {}
  }
}
