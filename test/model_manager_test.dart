import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:aiyi/services/asr/model_manager.dart';
import 'package:aiyi/services/models.dart';

class _TestPathProviderPlatform extends PathProviderPlatform {
  _TestPathProviderPlatform(this.supportPath);

  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

Future<File> _createTestArchive(Directory dir) async {
  final archive = Archive();
  final modelBytes = List<int>.generate(16, (index) => index);
  final tokensBytes = utf8.encode('a\n');
  archive.addFile(
    ArchiveFile('test-model/model.int8.onnx', modelBytes.length, modelBytes),
  );
  archive.addFile(
    ArchiveFile('test-model/tokens.txt', tokensBytes.length, tokensBytes),
  );
  final tarData = TarEncoder().encode(archive);
  final bzipData = BZip2Encoder().encode(tarData);
  final file = File(path.join(dir.path, 'model.tar.bz2'));
  await file.writeAsBytes(bzipData, flush: true);
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('install extracts model files from file url', () async {
    final tempDir = await Directory.systemTemp.createTemp('aiyi-model-test');
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPathProviderPlatform(tempDir.path);

    addTearDown(() async {
      PathProviderPlatform.instance = previous;
      await tempDir.delete(recursive: true);
    });

    final archiveFile = await _createTestArchive(tempDir);
    final entry = ModelEntry(
      id: 'paraformer-zh-small-2024-03-09',
      name: 'Paraformer 中文小模型 2024-03-09',
      tier: '极速',
      description: '测试模型',
      url: archiveFile.uri.toString(),
      modelType: 'paraformer',
    );

    final manager = ModelManager();
    final installed = await manager.install(entry);

    expect(installed.directory, path.join(tempDir.path, 'models', entry.id));
    expect(File(installed.modelFile).existsSync(), true);
    expect(File(installed.tokensFile).existsSync(), true);
  });
}
