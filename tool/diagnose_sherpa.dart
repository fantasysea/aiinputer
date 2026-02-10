import 'dart:io';

import 'package:path/path.dart' as path;

import 'package:aiyi/services/asr/sherpa_onnx_service.dart';
import 'package:aiyi/services/models.dart';

Future<void> main(List<String> args) async {
  final defaultRoot =
      '/tmp/aiyi-model/sherpa-onnx-paraformer-zh-small-2024-03-09';
  final modelPath = args.isNotEmpty
      ? args[0]
      : path.join(defaultRoot, 'model.int8.onnx');
  final tokensPath = args.length > 1
      ? args[1]
      : path.join(defaultRoot, 'tokens.txt');
  final wavPath = args.length > 2 ? args[2] : '/tmp/aiyi-model/sample.wav';

  final model = InstalledModel(
    id: 'diagnose-model',
    name: 'diagnose-model',
    directory: path.dirname(modelPath),
    modelFile: modelPath,
    tokensFile: tokensPath,
    modelType: 'paraformer',
  );

  final service = SherpaOnnxService();

  final home = Platform.environment['HOME'] ?? '';
  final appSupport = home.isEmpty
      ? ''
      : path.join(home, 'Library', 'Application Support', 'aiyi');
  stdout.writeln('AppSupportGuess: $appSupport');
  stdout.writeln('ModelsDirGuess: ${path.join(appSupport, "models")}');
  stdout.writeln('RuntimeReady: ${service.hasRuntimeLibrary(null)}');

  stdout.writeln('Model: $modelPath');
  stdout.writeln('Tokens: $tokensPath');
  stdout.writeln('Wav: $wavPath');
  try {
    await service.loadModel(model, nativeLibraryPath: null);
    stdout.writeln('Load model: ok');
    final result = await service.recognize(wavPath);
    stdout.writeln('Recognize result: ${result.isEmpty ? '(empty)' : result}');
  } catch (error, stack) {
    stderr.writeln('Load/recognize error: $error');
    stderr.writeln(stack);
  } finally {
    service.dispose();
  }
}
