import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class LogService {
  static final LogService _instance = LogService._();
  LogService._();

  factory LogService() => _instance;

  File? _file;
  Future<File>? _fileFuture;
  Future<void> _writeQueue = Future<void>.value();

  Future<File> _ensureFile() async {
    if (_file != null) {
      return _file!;
    }
    _fileFuture ??= () async {
      final base = await getApplicationSupportDirectory();
      final dir = Directory(path.join(base.path, 'logs'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File(path.join(dir.path, 'aiyi.log'));
      _file = file;
      return file;
    }();
    return _fileFuture!;
  }

  static String _ts() => DateTime.now().toIso8601String();

  static void i(String message) {
    _instance._write('INFO', message);
  }

  static void w(String message) {
    _instance._write('WARN', message);
  }

  static void e(String message, {Object? error, StackTrace? stackTrace}) {
    final suffix = error == null
        ? ''
        : '\n  error: $error${stackTrace == null ? '' : '\n  stack: $stackTrace'}';
    _instance._write('ERROR', '$message$suffix');
  }

  static Future<String?> logFilePath() async {
    try {
      final file = await _instance._ensureFile();
      return file.path;
    } catch (_) {
      return null;
    }
  }

  void _write(String level, String message) {
    final line = '[${_ts()}][$level] $message';
    debugPrint(line);

    // Best-effort file logging. Never crash the app for logging failures.
    // Serialize writes to avoid interleaving/corrupting log lines.
    _writeQueue = _writeQueue.then((_) async {
      try {
        final file = await _ensureFile();
        await file.writeAsString('$line\n', mode: FileMode.append);
      } catch (_) {
        return;
      }
    });
  }
}
