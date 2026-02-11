import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:aiyi/app/app_controller.dart';
import 'package:aiyi/services/asr/model_manager.dart';
import 'package:aiyi/services/asr/sherpa_onnx_service.dart';
import 'package:aiyi/services/audio_recorder_service.dart';
import 'package:aiyi/services/correction_service.dart';
import 'package:aiyi/services/hotkey_service.dart';
import 'package:aiyi/services/inject/text_injector.dart';
import 'package:aiyi/services/models.dart';
import 'package:aiyi/services/storage/settings_store.dart';
import 'package:aiyi/services/tray_service.dart';
import 'package:aiyi/ui/pages/model_manager_page.dart';

class _TestPathProviderPlatform extends PathProviderPlatform {
  _TestPathProviderPlatform(this.supportPath);

  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

class _FakeSettingsStore extends SettingsStore {
  @override
  Future<AppSettings> load() async => AppSettings.defaults();

  @override
  Future<void> save(AppSettings settings) async {}
}

class _FakeSherpaOnnxService extends SherpaOnnxService {
  @override
  Future<void> loadModel(
    InstalledModel model, {
    required String? nativeLibraryPath,
  }) async {}

  @override
  Future<String> recognize(String wavPath) async => '';

  @override
  void dispose() {}
}

class _FakeAudioRecorderService extends AudioRecorderService {
  @override
  Stream<double> get amplitudeStream => Stream<double>.empty();

  @override
  Future<String?> start() async => null;

  @override
  Future<String?> stop() async => null;

  @override
  Future<void> dispose() async {}
}

class _FakeCorrectionService extends CorrectionService {
  @override
  Future<String> correctText(String input, AppSettings settings) async => input;
}

class _FakeHotkeyService extends HotkeyService {
  @override
  Future<void> register(
    String hotkey, {
    required HotKeyHandler onKeyDown,
    required HotKeyHandler onKeyUp,
  }) async {}

  @override
  Future<void> unregister() async {}
}

Future<File> _createTestArchive(Directory directory) async {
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
  final file = File(path.join(directory.path, 'model.tar.bz2'));
  await file.writeAsBytes(bzipData, flush: true);
  return file;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('本地导入可完成安装', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    final tempDir = await Directory.systemTemp.createTemp('aiyi-import-test');
    final previousProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPathProviderPlatform(tempDir.path);

    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      PathProviderPlatform.instance = previousProvider;
      await tempDir.delete(recursive: true);
    });

    final archiveFile = await _createTestArchive(tempDir);
    final controller = AppController(
      settingsStore: _FakeSettingsStore(),
      modelManager: ModelManager(),
      sherpaOnnxService: _FakeSherpaOnnxService(),
      audioRecorderService: _FakeAudioRecorderService(),
      correctionService: _FakeCorrectionService(),
      textInjector: TextInjector(),
      hotkeyService: _FakeHotkeyService(),
      trayService: TrayService(
        onShowFloatingWindow: () {},
        onStartRecording: () {},
        onStopRecording: () {},
        onToggleCorrection: () {},
        onOpenModelManager: () {},
        onOpenHistory: () {},
        onOpenSettings: () {},
        onExit: () {},
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: ModelManagerPage(controller: controller)),
    );
    await tester.pumpAndSettle();

    final pathField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == '模型包路径',
    );
    await tester.enterText(pathField, archiveFile.path);

    final importButton = find.byKey(const Key('local-import-button'));
    await tester.ensureVisible(importButton);
    await tester.tap(importButton);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.textContaining('导入完成'), findsOneWidget);
  });
}
