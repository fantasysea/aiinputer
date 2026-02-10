import 'package:flutter_test/flutter_test.dart';

import 'package:aiyi/services/hotkey_service.dart';

void main() {
  test('解析快捷键', () {
    final service = HotkeyService();
    final hotKey = service.parseHotKey('ALT+SPACE');
    final formatted = service.formatHotKey(hotKey);
    expect(formatted, 'ALT+SPACE');
  });
}
