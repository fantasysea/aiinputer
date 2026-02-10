import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models.dart';

class HistoryStore {
  HistoryStore({required this.retentionDays});

  final int retentionDays;

  Future<List<HistoryEntry>> load() async {
    final file = await _getFile();
    if (!await file.exists()) {
      return [];
    }
    try {
      final raw = await file.readAsString();
      if (raw.isEmpty) {
        return [];
      }
      final data = jsonDecode(raw) as List<dynamic>;
      final entries = data
          .whereType<Map<String, Object?>>()
          .map(HistoryEntry.fromJson)
          .toList();
      final cleaned = _applyRetention(entries);
      if (cleaned.length != entries.length) {
        await _save(cleaned);
      }
      return cleaned;
    } catch (_) {
      return [];
    }
  }

  Future<void> addEntry(HistoryEntry entry) async {
    final entries = await load();
    final updated = [entry, ...entries];
    await _save(_applyRetention(updated));
  }

  Future<void> clear() async {
    final file = await _getFile();
    if (await file.exists()) {
      await file.writeAsString('[]');
    }
  }

  List<HistoryEntry> _applyRetention(List<HistoryEntry> entries) {
    final cutoff = DateTime.now().subtract(Duration(days: retentionDays));
    return entries.where((entry) => entry.createdAt.isAfter(cutoff)).toList();
  }

  Future<void> _save(List<HistoryEntry> entries) async {
    final file = await _getFile();
    final encoded = jsonEncode(entries.map((entry) => entry.toJson()).toList());
    await file.writeAsString(encoded);
  }

  Future<File> _getFile() async {
    final directory = await getApplicationSupportDirectory();
    final filePath = path.join(directory.path, 'history.json');
    return File(filePath);
  }
}
