import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models.dart';

class ModelManager {
  static const _registryFile = 'models.json';

  Future<List<InstalledModel>> listInstalled() async {
    final file = await _getRegistryFile();
    if (!await file.exists()) {
      final scanned = await _scanModelsDir();
      if (scanned.isNotEmpty) {
        await _writeRegistry(scanned);
      }
      return scanned;
    }
    try {
      final raw = await file.readAsString();
      if (raw.isEmpty) {
        final scanned = await _scanModelsDir();
        if (scanned.isNotEmpty) {
          await _writeRegistry(scanned);
        }
        return scanned;
      }
      final data = jsonDecode(raw) as List<dynamic>;
      final installed = data
          .whereType<Map<String, Object?>>()
          .map(InstalledModel.fromJson)
          .toList();
      if (installed.isNotEmpty) {
        return installed;
      }
      final scanned = await _scanModelsDir();
      if (scanned.isNotEmpty) {
        await _writeRegistry(scanned);
      }
      return scanned;
    } catch (_) {
      final scanned = await _scanModelsDir();
      if (scanned.isNotEmpty) {
        await _writeRegistry(scanned);
      }
      return scanned;
    }
  }

  Future<InstalledModel> install(
    ModelEntry entry, {
    void Function(double progress)? onProgress,
  }) async {
    final modelsDir = await _ensureModelsDir();
    final archiveFile = File(path.join(modelsDir.path, '${entry.id}.tar.bz2'));
    final stagingDir = Directory(
      path.join(modelsDir.path, '${entry.id}.staging'),
    );
    final targetDir = Directory(path.join(modelsDir.path, entry.id));

    try {
      await _download(entry.url, archiveFile.path, onProgress: onProgress);
      await _recreateDir(stagingDir);
      await _extractArchive(archiveFile.path, stagingDir.path);

      final resolvedDir = await _resolveModelDir(stagingDir);
      final promotedDir = await _promoteModelDir(
        resolvedDir,
        targetDir,
        stagingDir,
      );
      final modelFile = await _findModelFile(promotedDir);
      final tokensFile = await _findTokensFile(promotedDir);

      final installed = InstalledModel(
        id: entry.id,
        name: entry.name,
        directory: promotedDir.path,
        modelFile: modelFile.path,
        tokensFile: tokensFile.path,
        modelType: entry.modelType,
      );

      await _saveInstalled(installed);
      return installed;
    } catch (_) {
      await _safeDeleteDir(stagingDir);
      await _safeDeleteFile(archiveFile);
      rethrow;
    } finally {
      await _safeDeleteFile(archiveFile);
    }
  }

  Future<void> remove(String id) async {
    final models = await listInstalled();
    final updated = models.where((model) => model.id != id).toList();
    await _writeRegistry(updated);
  }

  Future<void> uninstall(InstalledModel model) async {
    await _safeDeleteDir(Directory(model.directory));
    await remove(model.id);
  }

  Future<void> _saveInstalled(InstalledModel model) async {
    final models = await listInstalled();
    final updated = [model, ...models.where((item) => item.id != model.id)];
    await _writeRegistry(updated);
  }

  Future<void> _writeRegistry(List<InstalledModel> models) async {
    final file = await _getRegistryFile();
    final payload = jsonEncode(models.map((model) => model.toJson()).toList());
    await file.writeAsString(payload);
  }

  Future<File> _getRegistryFile() async {
    final dir = await _ensureModelsDir();
    return File(path.join(dir.path, _registryFile));
  }

  Future<void> _recreateDir(Directory dir) async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await dir.create(recursive: true);
  }

  Future<Directory> _promoteModelDir(
    Directory resolvedDir,
    Directory targetDir,
    Directory stagingDir,
  ) async {
    if (await targetDir.exists()) {
      await targetDir.delete(recursive: true);
    }
    if (resolvedDir.path == stagingDir.path) {
      await stagingDir.rename(targetDir.path);
      return targetDir;
    }
    await resolvedDir.rename(targetDir.path);
    await _safeDeleteDir(stagingDir);
    return targetDir;
  }

  Future<void> _safeDeleteDir(Directory dir) async {
    try {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      return;
    }
  }

  Future<void> _safeDeleteFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      return;
    }
  }

  Future<List<InstalledModel>> _scanModelsDir() async {
    final dir = await _ensureModelsDir();
    final entries = dir
        .listSync()
        .whereType<Directory>()
        .where((entry) => path.basename(entry.path) != _registryFile)
        .toList();
    final results = <InstalledModel>[];
    for (final entry in entries) {
      try {
        final modelFile = await _findModelFile(entry);
        final tokensFile = await _findTokensFile(entry);
        final id = path.basename(entry.path);
        results.add(
          InstalledModel(
            id: id,
            name: id,
            directory: entry.path,
            modelFile: modelFile.path,
            tokensFile: tokensFile.path,
            modelType: 'paraformer',
          ),
        );
      } catch (_) {
        continue;
      }
    }
    return results;
  }

  Future<Directory> _ensureModelsDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(path.join(base.path, 'models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _download(
    String url,
    String outputPath, {
    void Function(double progress)? onProgress,
  }) async {
    final uri = Uri.parse(url);
    if (uri.scheme == 'file') {
      final source = File(uri.toFilePath());
      if (!await source.exists()) {
        throw Exception('模型文件不存在');
      }
      await source.copy(outputPath);
      onProgress?.call(1);
      return;
    }

    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw Exception('不支持的下载协议');
    }

    final request = await HttpClient().getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw Exception('模型下载失败：${response.statusCode}');
    }

    final total = response.contentLength;
    final file = File(outputPath);
    final sink = file.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0) {
          onProgress?.call(received / total);
        }
      }
    } catch (error) {
      await sink.flush();
      await sink.close();
      rethrow;
    }

    await sink.flush();
    await sink.close();
    onProgress?.call(1);
  }

  Future<void> _extractArchive(String archivePath, String outputDir) async {
    final tarSucceeded = await _tryExtractWithTar(archivePath, outputDir);
    if (tarSucceeded) {
      return;
    }

    final tarPath = '$archivePath.tar';
    final inputStream = InputFileStream(archivePath);
    final outputStream = OutputFileStream(tarPath);
    final decoder = BZip2Decoder();
    final ok = decoder.decodeStream(inputStream, outputStream);
    await outputStream.close();
    inputStream.close();
    if (!ok) {
      await _safeDeleteFile(File(tarPath));
      throw Exception('模型解压失败');
    }

    final tarStream = InputFileStream(tarPath);
    final archive = TarDecoder().decodeStream(tarStream);
    tarStream.close();
    for (final file in archive) {
      final filename = path.join(outputDir, file.name);
      if (file.isFile) {
        final outFile = File(filename);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(filename).create(recursive: true);
      }
    }
    await _safeDeleteFile(File(tarPath));
  }

  Future<bool> _tryExtractWithTar(String archivePath, String outputDir) async {
    try {
      final result = await Process.run('tar', [
        '-xjf',
        archivePath,
        '-C',
        outputDir,
      ]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<Directory> _resolveModelDir(Directory extractDir) async {
    final entries = extractDir.listSync().whereType<Directory>().toList(
      growable: false,
    );
    if (entries.length == 1) {
      return entries.first;
    }
    return extractDir;
  }

  Future<File> _findModelFile(Directory dir) async {
    final files = await _findFiles(dir, (file) {
      final name = path.basename(file.path).toLowerCase();
      return name.endsWith('.onnx') && name.contains('model');
    });
    if (files.isEmpty) {
      throw Exception('未找到模型文件');
    }
    files.sort((a, b) => _modelFileScore(b).compareTo(_modelFileScore(a)));
    return files.first;
  }

  int _modelFileScore(File file) {
    final name = path.basename(file.path).toLowerCase();
    if (name.contains('int8')) {
      return 3;
    }
    if (name.contains('fp16')) {
      return 2;
    }
    return 1;
  }

  Future<File> _findTokensFile(Directory dir) async {
    final files = await _findFiles(dir, (file) {
      return path.basename(file.path) == 'tokens.txt';
    });
    if (files.isEmpty) {
      throw Exception('未找到 tokens.txt');
    }
    return files.first;
  }

  Future<List<File>> _findFiles(
    Directory dir,
    bool Function(File file) predicate,
  ) async {
    final results = <File>[];
    await for (final entity in dir.list(recursive: true)) {
      if (entity is File && predicate(entity)) {
        results.add(entity);
      }
    }
    return results;
  }

  String checksum(List<int> bytes) {
    return sha256.convert(bytes).toString();
  }
}
