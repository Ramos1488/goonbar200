import 'package:flutter_discord_rpc/flutter_discord_rpc.dart';

class Discord {
  static String status = 'Not connected. Enter your Discord Application ID in Settings.';

  static String? _id;

  static Future<void> init(String appId) async {
    if (!RegExp(r'^\d{15,25}$').hasMatch(appId)) {
      status = 'Enter your Discord Application ID in Settings.';
      return;
    }
    if (_id != null) {
      status = _id == appId ? 'Already connected. Press Test to check.' : 'Restart the app to use the new Application ID.';
      return;
    }
    try {
      await FlutterDiscordRPC.initialize(appId);
      _id = appId;
      FlutterDiscordRPC.instance.connect(autoRetry: true);
      status = 'Connecting… (the Discord desktop app must be running)';
    } catch (e) {
      if ('$e'.contains('already been initialized')) {
        _id = appId;
        status = 'Already connected. Press Test to check.';
      } else {
        status = 'Error: $e';
      }
    }
  }

  static Future<void> clear() async {
    try {
      await FlutterDiscordRPC.instance.clearActivity();
    } catch (_) {}
  }

  static Future<void> set(String track, int start, int end) async {
    try {
      await FlutterDiscordRPC.instance.setActivity(
        activity: RPCActivity(
          details: track,
          state: 'Listening on GoonBar200',
          assets: const RPCAssets(largeImage: 'logo', largeText: 'GoonBar200'),
          timestamps: RPCTimestamps(start: start, end: end),
        ),
      );
      status = 'Showing activity ✓';
    } catch (e) {
      status = 'Error: $e';
    }
  }
}
