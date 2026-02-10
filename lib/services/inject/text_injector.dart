import 'package:flutter/services.dart';

class TextInjector {
  static const MethodChannel _channel = MethodChannel('aiyi/input');

  Future<bool> hasAccessibilityPermission() async {
    final result = await _channel.invokeMethod<bool>(
      'hasAccessibilityPermission',
    );
    return result ?? false;
  }

  Future<bool> requestAccessibilityPermission() async {
    final result = await _channel.invokeMethod<bool>(
      'requestAccessibilityPermission',
    );
    return result ?? false;
  }

  Future<void> pasteText(String text) async {
    await _channel.invokeMethod<void>('pasteText', {'text': text});
  }

  Future<void> typeText(String text) async {
    await _channel.invokeMethod<void>('typeText', {'text': text});
  }
}
