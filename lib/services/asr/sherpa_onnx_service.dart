import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as path;

import '../models.dart';
import 'sherpa_onnx_bindings.dart';

class SherpaOnnxService {
  SherpaOnnxBindings? _bindings;
  Pointer<SherpaOnnxOfflineRecognizer>? _recognizer;
  InstalledModel? _model;
  final List<Pointer<Utf8>> _allocatedStrings = [];

  bool get isReady => _recognizer != null;

  bool hasRuntimeLibrary(String? libraryPath) {
    return _findRuntimeDirectory(libraryPath) != null;
  }

  Future<void> loadModel(
    InstalledModel model, {
    required String? nativeLibraryPath,
  }) async {
    _disposeRecognizer();
    _bindings = SherpaOnnxBindings(_openLibrary(nativeLibraryPath));

    final config = calloc<SherpaOnnxOfflineRecognizerConfig>();
    final modelConfig = config.ref.model_config;

    modelConfig.debug = 0;
    modelConfig.num_threads = 2;
    modelConfig.provider = _allocString('cpu');
    modelConfig.tokens = _allocString(model.tokensFile);

    modelConfig.paraformer.model = _allocString(model.modelFile);

    config.ref.decoding_method = _allocString('greedy_search');

    final recognizer = _bindings!.createOfflineRecognizer(config);
    calloc.free(config);

    if (recognizer == nullptr) {
      throw Exception('加载模型失败');
    }

    _recognizer = recognizer;
    _model = model;
  }

  Future<String> recognize(String wavPath) async {
    final bindings = _bindings;
    final recognizer = _recognizer;
    if (bindings == null || recognizer == null) {
      throw Exception('模型未加载');
    }

    final wavPtr = bindings.readWave(wavPath.toNativeUtf8());
    if (wavPtr == nullptr) {
      throw Exception('读取音频失败');
    }

    final stream = bindings.createOfflineStream(recognizer);
    if (stream == nullptr) {
      bindings.freeWave(wavPtr);
      throw Exception('创建识别流失败');
    }

    bindings.acceptWaveformOffline(
      stream,
      wavPtr.ref.sample_rate,
      wavPtr.ref.samples,
      wavPtr.ref.num_samples,
    );
    bindings.decodeOfflineStream(recognizer, stream);

    final resultPtr = bindings.getOfflineStreamResult(stream);
    final text = resultPtr.ref.text.toDartString();

    bindings.destroyOfflineRecognizerResult(resultPtr);
    bindings.destroyOfflineStream(stream);
    bindings.freeWave(wavPtr);

    return text;
  }

  InstalledModel? get currentModel => _model;

  void dispose() {
    _disposeRecognizer();
    _allocatedStrings.clear();
  }

  void _disposeRecognizer() {
    final bindings = _bindings;
    final recognizer = _recognizer;
    if (bindings != null && recognizer != null) {
      bindings.destroyOfflineRecognizer(recognizer);
    }
    _recognizer = null;
    _model = null;
    for (final pointer in _allocatedStrings) {
      calloc.free(pointer);
    }
    _allocatedStrings.clear();
  }

  Pointer<Utf8> _allocString(String value) {
    final pointer = value.toNativeUtf8();
    _allocatedStrings.add(pointer);
    return pointer;
  }

  DynamicLibrary _openLibrary(String? libraryPath) {
    final names = _libraryNames();
    final resolvedDir = _findRuntimeDirectory(libraryPath);
    if (resolvedDir != null) {
      final resolved = _resolveLibraryInDir(resolvedDir, names);
      if (resolved != null) {
        return DynamicLibrary.open(resolved);
      }
    }

    for (final candidate in _searchCandidates(names)) {
      if (File(candidate).existsSync()) {
        return DynamicLibrary.open(candidate);
      }
    }

    for (final name in names) {
      try {
        return DynamicLibrary.open(name);
      } catch (_) {
        continue;
      }
    }

    throw Exception('未找到 sherpa-onnx 运行库');
  }

  String? resolveRuntimeDirectory(String? libraryPath) {
    return _findRuntimeDirectory(libraryPath);
  }

  List<String> _libraryNames() {
    if (Platform.isMacOS) {
      return ['libsherpa-onnx-c-api.dylib', 'libsherpa-onnx.dylib'];
    }
    if (Platform.isWindows) {
      return ['sherpa-onnx-c-api.dll', 'sherpa-onnx.dll'];
    }
    return ['libsherpa-onnx-c-api.so', 'libsherpa-onnx.so'];
  }

  List<String> _runtimeMarkers() {
    if (Platform.isMacOS) {
      return ['libsherpa-onnx-c-api.dylib', 'libonnxruntime.dylib'];
    }
    return _libraryNames();
  }

  String? _resolveLibraryInDir(String dirPath, List<String> names) {
    for (final name in names) {
      final direct = path.join(dirPath, name);
      if (File(direct).existsSync()) {
        return direct;
      }
      final nested = path.join(dirPath, 'lib', name);
      if (File(nested).existsSync()) {
        return nested;
      }
    }
    return null;
  }

  bool _dirHasRuntime(Directory dir, List<String> markers) {
    var sherpaFound = false;
    var onnxFound = false;
    for (final name in markers) {
      final direct = File(path.join(dir.path, name));
      final nested = File(path.join(dir.path, 'lib', name));
      final exists = direct.existsSync() || nested.existsSync();
      if (name.contains('sherpa-onnx-c-api')) {
        sherpaFound = sherpaFound || exists;
        continue;
      }
      if (name.contains('libonnxruntime')) {
        onnxFound = onnxFound || exists;
      }
    }
    if (!onnxFound) {
      final patterns = ['libonnxruntime.dylib', 'libonnxruntime.'];
      for (final pattern in patterns) {
        final direct = Directory(dir.path).listSync().whereType<File>().any(
          (file) => file.path.contains(pattern),
        );
        final nestedDir = Directory(path.join(dir.path, 'lib'));
        final nested = nestedDir.existsSync()
            ? nestedDir.listSync().whereType<File>().any(
                (file) => file.path.contains(pattern),
              )
            : false;
        if (direct || nested) {
          onnxFound = true;
          break;
        }
      }
    }
    return sherpaFound && onnxFound;
  }

  String? _findRuntimeDirectory(String? libraryPath) {
    final markers = _runtimeMarkers();
    if (libraryPath != null && libraryPath.isNotEmpty) {
      final file = File(libraryPath);
      if (file.existsSync()) {
        final parent = file.parent;
        if (_dirHasRuntime(parent, markers)) {
          return parent.path;
        }
      }
      final dir = Directory(libraryPath);
      if (dir.existsSync()) {
        if (_dirHasRuntime(dir, markers)) {
          return dir.path;
        }
        final children = dir.listSync().whereType<Directory>();
        for (final child in children) {
          if (_dirHasRuntime(child, markers)) {
            return child.path;
          }
        }
      }
    }

    final roots = _searchRoots();
    for (final root in roots) {
      final dir = Directory(root);
      if (!dir.existsSync()) {
        continue;
      }
      if (_dirHasRuntime(dir, markers)) {
        return dir.path;
      }
      final children = dir.listSync().whereType<Directory>();
      for (final child in children) {
        if (_dirHasRuntime(child, markers)) {
          return child.path;
        }
      }
    }
    return null;
  }

  List<String> _searchRoots() {
    final roots = <String>[];
    final platformDir = Platform.isMacOS
        ? 'macos'
        : Platform.isWindows
        ? 'windows'
        : 'linux';
    final home = Platform.environment['HOME'] ?? '';
    final appSupportDir = home.isEmpty
        ? ''
        : path.join(
            home,
            'Library',
            'Application Support',
            'aiyi',
            'runtime',
            'sherpa-onnx',
            platformDir,
          );
    final runtimeDir = path.join(
      Directory.current.path,
      'runtime',
      'sherpa-onnx',
      platformDir,
    );
    final thirdPartyDir = path.join(
      Directory.current.path,
      'third_party',
      'sherpa-onnx',
      platformDir,
    );
    final exeDir = File(Platform.resolvedExecutable).parent;

    roots.addAll([runtimeDir, thirdPartyDir, exeDir.path]);
    if (appSupportDir.isNotEmpty) {
      roots.add(appSupportDir);
    }
    if (Platform.isMacOS) {
      final frameworksDir = path.join(exeDir.parent.path, 'Frameworks');
      final resourcesDir = path.join(exeDir.parent.path, 'Resources');
      roots.addAll([frameworksDir, resourcesDir]);
    }
    return roots;
  }

  List<String> _searchCandidates(List<String> names) {
    final candidates = <String>[];
    for (final root in _searchRoots()) {
      for (final name in names) {
        candidates.add(path.join(root, name));
        candidates.add(path.join(root, 'lib', name));
      }
      final rootDir = Directory(root);
      if (rootDir.existsSync()) {
        for (final entry in rootDir.listSync().whereType<Directory>()) {
          for (final name in names) {
            candidates.add(path.join(entry.path, name));
            candidates.add(path.join(entry.path, 'lib', name));
          }
        }
      }
    }
    return candidates;
  }
}
