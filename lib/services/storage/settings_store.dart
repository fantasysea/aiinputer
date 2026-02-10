import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class SettingsStore {
  static const _key = 'app_settings';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return _platformDefaults();
    }
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      return AppSettings.fromJson(json);
    } catch (_) {
      return _platformDefaults();
    }
  }

  AppSettings _platformDefaults() {
    final defaults = AppSettings.defaults();
    if (Platform.isMacOS) {
      return defaults.copyWith(hotkey: 'OPTION+SPACE');
    }
    if (Platform.isWindows) {
      return defaults.copyWith(hotkey: 'ALT+SPACE');
    }
    return defaults;
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(settings.toJson()));
  }
}
