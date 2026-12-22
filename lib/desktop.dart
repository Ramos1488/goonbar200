import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Windows extras: tray icon, global hotkeys (Ctrl+Alt+Space/←/→), mini always-on-top window.
class Desktop with TrayListener, WindowListener {
  static final Desktop _i = Desktop._();
  Desktop._();
  VoidCallback? _toggle, _next, _prev;
  static Size? _saved;

  static Future<void> preInit() async {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setPreventClose(true);
    } catch (_) {}
  }

  static Future<void> init({required VoidCallback toggle, required VoidCallback next, required VoidCallback prev}) async {
    _i._toggle = toggle;
    _i._next = next;
    _i._prev = prev;
    try {
      windowManager.addListener(_i);
      trayManager.addListener(_i);
      await trayManager.setIcon('assets/tray.ico');
      await trayManager.setToolTip('GoonBar200');
      await trayManager.setContextMenu(Menu(items: [
        MenuItem(key: 'show', label: 'Show GoonBar200'),
        MenuItem(key: 'pp', label: 'Play / Pause'),
        MenuItem(key: 'next', label: 'Next'),
        MenuItem(key: 'prev', label: 'Previous'),
        MenuItem.separator(),
        MenuItem(key: 'exit', label: 'Exit'),
      ]));
    } catch (_) {}
    try {
      await hotKeyManager.unregisterAll();
      final keys = {PhysicalKeyboardKey.space: toggle, PhysicalKeyboardKey.arrowRight: next, PhysicalKeyboardKey.arrowLeft: prev};
      for (final e in keys.entries) {
        await hotKeyManager.register(
          HotKey(key: e.key, modifiers: [HotKeyModifier.control, HotKeyModifier.alt], scope: HotKeyScope.system),
          keyDownHandler: (_) => e.value(),
        );
      }
    } catch (_) {}
  }

  static Future<void> setMini(bool mini) async {
    try {
      if (mini) {
        _saved = await windowManager.getSize();
        await windowManager.setAlwaysOnTop(true);
        await windowManager.setSize(const Size(420, 280));
      } else {
        await windowManager.setAlwaysOnTop(false);
        await windowManager.setSize(_saved ?? const Size(1000, 700));
      }
    } catch (_) {}
  }

  @override
  void onWindowClose() => windowManager.hide();

  @override
  void onTrayIconMouseDown() {
    windowManager.show();
    windowManager.focus();
  }

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem item) {
    switch (item.key) {
      case 'show':
        windowManager.show();
        windowManager.focus();
      case 'pp':
        _toggle?.call();
      case 'next':
        _next?.call();
      case 'prev':
        _prev?.call();
      case 'exit':
        windowManager.destroy();
    }
  }
}
