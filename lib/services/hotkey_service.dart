import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

class HotkeyService {
  HotKey? _current;

  HotKey? get current => _current;

  Future<void> register(
    String hotkey, {
    required HotKeyHandler onKeyDown,
    required HotKeyHandler onKeyUp,
  }) async {
    await hotKeyManager.unregisterAll();
    final parsed = parseHotKey(hotkey);
    _current = parsed;
    await hotKeyManager.register(
      parsed,
      keyDownHandler: onKeyDown,
      keyUpHandler: onKeyUp,
    );
  }

  Future<void> unregister() async {
    await hotKeyManager.unregisterAll();
    _current = null;
  }

  String formatHotKey(HotKey hotKey) {
    final buffer = <String>[];
    for (final modifier in hotKey.modifiers ?? []) {
      buffer.add(_formatModifier(modifier));
    }
    buffer.add(_formatKey(hotKey.logicalKey));
    return buffer.join('+').toUpperCase();
  }

  HotKey parseHotKey(String value) {
    final parts = value.split('+').map((part) => part.trim()).toList();
    if (parts.isEmpty) {
      return HotKey(key: LogicalKeyboardKey.space);
    }
    final keyName = parts.removeLast().toUpperCase();
    final modifiers = parts
        .map((modifier) => _parseModifier(modifier.toUpperCase()))
        .whereType<HotKeyModifier>()
        .toList();

    return HotKey(
      key: _parseKey(keyName),
      modifiers: modifiers,
      scope: HotKeyScope.system,
    );
  }

  String _formatModifier(HotKeyModifier modifier) {
    switch (modifier) {
      case HotKeyModifier.alt:
        return 'Alt';
      case HotKeyModifier.control:
        return 'Ctrl';
      case HotKeyModifier.shift:
        return 'Shift';
      case HotKeyModifier.meta:
        return 'Meta';
      case HotKeyModifier.fn:
        return 'Fn';
      case HotKeyModifier.capsLock:
        return 'Caps';
    }
  }

  String _formatKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.space) {
      return 'Space';
    }
    if (key.keyLabel.isNotEmpty) {
      return key.keyLabel.toUpperCase();
    }
    return key.debugName ?? 'Key';
  }

  HotKeyModifier? _parseModifier(String value) {
    switch (value) {
      case 'ALT':
      case 'OPTION':
        return HotKeyModifier.alt;
      case 'CTRL':
      case 'CONTROL':
        return HotKeyModifier.control;
      case 'SHIFT':
        return HotKeyModifier.shift;
      case 'META':
      case 'CMD':
      case 'COMMAND':
        return HotKeyModifier.meta;
      case 'FN':
        return HotKeyModifier.fn;
      default:
        return null;
    }
  }

  LogicalKeyboardKey _parseKey(String value) {
    switch (value) {
      case 'SPACE':
        return LogicalKeyboardKey.space;
      case 'ENTER':
        return LogicalKeyboardKey.enter;
      case 'TAB':
        return LogicalKeyboardKey.tab;
      case 'ESC':
      case 'ESCAPE':
        return LogicalKeyboardKey.escape;
      default:
        final key = _basicKeyMap[value];
        return key ?? LogicalKeyboardKey.space;
    }
  }

  static const _basicKeyMap = <String, LogicalKeyboardKey>{
    'A': LogicalKeyboardKey.keyA,
    'B': LogicalKeyboardKey.keyB,
    'C': LogicalKeyboardKey.keyC,
    'D': LogicalKeyboardKey.keyD,
    'E': LogicalKeyboardKey.keyE,
    'F': LogicalKeyboardKey.keyF,
    'G': LogicalKeyboardKey.keyG,
    'H': LogicalKeyboardKey.keyH,
    'I': LogicalKeyboardKey.keyI,
    'J': LogicalKeyboardKey.keyJ,
    'K': LogicalKeyboardKey.keyK,
    'L': LogicalKeyboardKey.keyL,
    'M': LogicalKeyboardKey.keyM,
    'N': LogicalKeyboardKey.keyN,
    'O': LogicalKeyboardKey.keyO,
    'P': LogicalKeyboardKey.keyP,
    'Q': LogicalKeyboardKey.keyQ,
    'R': LogicalKeyboardKey.keyR,
    'S': LogicalKeyboardKey.keyS,
    'T': LogicalKeyboardKey.keyT,
    'U': LogicalKeyboardKey.keyU,
    'V': LogicalKeyboardKey.keyV,
    'W': LogicalKeyboardKey.keyW,
    'X': LogicalKeyboardKey.keyX,
    'Y': LogicalKeyboardKey.keyY,
    'Z': LogicalKeyboardKey.keyZ,
    '0': LogicalKeyboardKey.digit0,
    '1': LogicalKeyboardKey.digit1,
    '2': LogicalKeyboardKey.digit2,
    '3': LogicalKeyboardKey.digit3,
    '4': LogicalKeyboardKey.digit4,
    '5': LogicalKeyboardKey.digit5,
    '6': LogicalKeyboardKey.digit6,
    '7': LogicalKeyboardKey.digit7,
    '8': LogicalKeyboardKey.digit8,
    '9': LogicalKeyboardKey.digit9,
  };
}
