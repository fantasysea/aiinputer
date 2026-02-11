import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import '../services/asr/model_catalog.dart';
import '../services/asr/model_manager.dart';
import '../services/asr/sherpa_onnx_service.dart';
import '../services/audio_recorder_service.dart';
import '../services/correction_service.dart';
import '../services/hotkey_service.dart';
import '../services/inject/text_injector.dart';
import '../services/log_service.dart';
import '../services/models.dart';
import '../services/storage/history_store.dart';
import '../services/storage/settings_store.dart';
import '../services/tray_service.dart';
import 'app_state.dart';

class AppController extends ChangeNotifier {
  static const bool _smokeMode = bool.fromEnvironment(
    'AIYI_SMOKE',
    defaultValue: false,
  );
  AppController({
    required SettingsStore settingsStore,
    required ModelManager modelManager,
    required SherpaOnnxService sherpaOnnxService,
    required AudioRecorderService audioRecorderService,
    required CorrectionService correctionService,
    required TextInjector textInjector,
    required HotkeyService hotkeyService,
    required TrayService trayService,
  }) : _settingsStore = settingsStore,
       _modelManager = modelManager,
       _sherpaOnnxService = sherpaOnnxService,
       _audioRecorderService = audioRecorderService,
       _correctionService = correctionService,
       _textInjector = textInjector,
       _hotkeyService = hotkeyService,
       _trayService = trayService {
    _audioRecorderService.amplitudeStream.listen(_onAmplitude);
  }

  final SettingsStore _settingsStore;
  final ModelManager _modelManager;
  final SherpaOnnxService _sherpaOnnxService;
  final AudioRecorderService _audioRecorderService;
  final CorrectionService _correctionService;
  final TextInjector _textInjector;
  static const MethodChannel _windowChannel = MethodChannel('aiyi/window');
  final HotkeyService _hotkeyService;
  final TrayService _trayService;

  final navigatorKey = GlobalKey<NavigatorState>();

  static const Size _floatingSize = Size(320, 66);
  static const Size _panelMinSize = Size(640, 520);
  static const Size _panelMaxSize = Size(1920, 1200);
  static const Size _settingsSize = Size(1024, 800);
  static const Size _historySize = Size(1024, 800);
  static const Size _modelsSize = Size(1024, 800);

  AppStatus _status = AppStatus.idle;
  AppSettings _settings = AppSettings.defaults();
  // 波形初始值使用更明显的值以便可见
  List<double> _waveform = List.generate(18, (i) => 0.2 + (i % 3) * 0.15);
  List<HistoryEntry> _history = [];
  List<InstalledModel> _installedModels = [];
  InstalledModel? _activeModel;
  String? _errorMessage;
  String? _previewText;
  bool _isBusy = false;
  String? _downloadingModelId;
  double? _downloadProgress;
  String? _downloadError;
  HistoryStore? _historyStore;
  bool _didPromptRuntimeDownload = false;
  final List<Size> _panelStack = [];
  double? _runtimeDownloadProgress;
  String? _runtimeDownloadError;
  bool _hotkeySuspended = false;

  AppStatus get status => _status;
  AppSettings get settings => _settings;
  List<double> get waveform => _waveform;
  List<HistoryEntry> get history => _history;
  List<InstalledModel> get installedModels => _installedModels;
  InstalledModel? get activeModel => _activeModel;
  String? get errorMessage => _errorMessage;
  String? get previewText => _previewText;
  bool get isBusy => _isBusy;
  String? get downloadingModelId => _downloadingModelId;
  double? get downloadProgress => _downloadProgress;
  String? get downloadError => _downloadError;
  double? get runtimeDownloadProgress => _runtimeDownloadProgress;
  String? get runtimeDownloadError => _runtimeDownloadError;
  bool get isRuntimeDownloading => _runtimeDownloadProgress != null;
  bool get hasRuntimeLibrary =>
      _sherpaOnnxService.hasRuntimeLibrary(_settings.nativeLibraryPath);
  String? get resolvedRuntimePath =>
      _sherpaOnnxService.resolveRuntimeDirectory(_settings.nativeLibraryPath);

  Future<void> initialize() async {
    LogService.i('AppController.initialize');
    _settings = await _settingsStore.load();

    // Ensure the floating window has the correct transparency/corner radius
    // before user interaction.
    try {
      await _prepareFloatingWindow();
      await _showWindow(focus: false);
    } catch (error, stackTrace) {
      LogService.e(
        'prepareFloatingWindow_on_startup_failed',
        error: error,
        stackTrace: stackTrace,
      );
    }

    await _resolveRuntimePath();
    if (Platform.isMacOS && !hasRuntimeLibrary) {
      await downloadRuntime();
    }
    if (Platform.isMacOS &&
        !hasRuntimeLibrary &&
        _runtimeDownloadProgress == null) {
      await downloadRuntime();
    }
    _historyStore = HistoryStore(retentionDays: _settings.historyDays);
    _history = await _historyStore!.load();
    _installedModels = await _modelManager.listInstalled();
    final hasModels = _installedModels.isNotEmpty;
    _activeModel = _installedModels
        .where((model) => model.id == _settings.activeModelId)
        .cast<InstalledModel?>()
        .firstWhere((model) => model != null, orElse: () => null);
    if (_activeModel == null && _installedModels.isNotEmpty) {
      _activeModel = _installedModels.first;
      _settings = _settings.copyWith(activeModelId: _activeModel!.id);
      await _settingsStore.save(_settings);
    }

    if (_activeModel != null) {
      await _extractRuntimeIfNeeded();
      final hasRuntime = _sherpaOnnxService.hasRuntimeLibrary(
        _settings.nativeLibraryPath,
      );
      if (!hasRuntime) {
        _setStatus(
          AppStatus.error,
          '未找到 sherpa-onnx 运行库，请在设置中填写运行库路径，'
          '或将 libsherpa-onnx-c-api.dylib 放到 runtime/sherpa-onnx/macos。'
          '可从 https://github.com/k2-fsa/sherpa-onnx/releases 下载',
        );
        await _promptRuntimeDownload();
      } else {
        await _loadModel(_activeModel!);
      }
    }

    try {
      await _trayService.initialize();
      await _trayService.updateState(
        isRecording: _status == AppStatus.recording,
        correctionEnabled: _settings.correctionEnabled,
      );
    } catch (error) {
      _setStatus(AppStatus.error, '托盘初始化失败：$error');
    }

    await _registerHotkey();

    // Avoid checking microphone permission eagerly on startup.
    // On macOS, accessing microphone-related APIs can terminate the app if the
    // process isn't launched as a proper .app bundle (e.g. running the binary
    // directly during development). We only request/check mic permission when
    // the user starts recording.

    notifyListeners();

    if (_status == AppStatus.error) {
      await _prepareFloatingWindow();
      await _showWindow(focus: false);
    }

    if (!hasModels) {
      await openModelManager();
    }
  }

  /// 用于自动化页面巡检（smoke）场景的轻量初始化。
  ///
  /// 目标：能正常构建/导航页面，避免触发托盘、全局热键、录音、运行库下载等系统集成。
  Future<void> initializeForSmoke() async {
    _settings = await _settingsStore.load();
    _historyStore = HistoryStore(retentionDays: _settings.historyDays);
    try {
      _history = await _historyStore!.load();
    } catch (_) {
      _history = [];
    }
    try {
      _installedModels = await _modelManager.listInstalled();
    } catch (_) {
      _installedModels = [];
    }
    _activeModel = _installedModels
        .where((model) => model.id == _settings.activeModelId)
        .cast<InstalledModel?>()
        .firstWhere((model) => model != null, orElse: () => null);
    notifyListeners();
  }

  Future<void> openSettings() async {
    await reloadInstalledModels();
    await _openPanel('settings', _settingsSize);
  }

  Future<void> showFloatingWindow() async {
    // If any panel route is open, close it first.
    final navigator = navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }
    await _prepareFloatingWindow();
    await _showWindow(focus: false);
  }

  Future<void> openHistory() async {
    await _openPanel('history', _historySize);
  }

  Future<void> openModelManager() async {
    await reloadInstalledModels();
    await _openPanel('models', _modelsSize);
  }

  Future<void> startRecording() async {
    LogService.i('startRecording status=$_status busy=$_isBusy');
    if (_status == AppStatus.recording || _isBusy) {
      return;
    }
    _errorMessage = null;
    _previewText = null;

    if (_activeModel == null) {
      _setStatus(AppStatus.error, '尚未选择模型');
      await openModelManager();
      return;
    }
    if (!_sherpaOnnxService.isReady) {
      _setStatus(AppStatus.error, '识别引擎未加载（运行库缺失，不是模型）');
      await openSettings();
      return;
    }

    final hasAccessibility = await _textInjector
        .requestAccessibilityPermission();
    if (!hasAccessibility) {
      _setStatus(AppStatus.error, '缺少辅助功能权限，请在系统设置 -> 隐私与安全性中启用');
      await openSettings();
      return;
    }

    await _prepareFloatingWindow();
    await _showWindow(focus: false);

    String? path;
    try {
      path = await _audioRecorderService.start();
    } catch (error) {
      LogService.e('audio_start_failed', error: error);
      _setStatus(AppStatus.error, '启动录音失败：$error');
      await openSettings();
      return;
    }
    if (path == null) {
      _setStatus(AppStatus.error, '没有麦克风权限或启动录音失败');
      await openSettings();
      return;
    }

    _setStatus(AppStatus.recording, null);
    await _trayService.updateState(
      isRecording: true,
      correctionEnabled: _settings.correctionEnabled,
    );
  }

  Future<void> stopRecording() async {
    LogService.i('stopRecording status=$_status');
    if (_status != AppStatus.recording) {
      return;
    }
    _setStatus(AppStatus.recognizing, null);

    final path = await _audioRecorderService.stop();
    if (path == null) {
      _setStatus(AppStatus.error, '停止录音失败');
      return;
    }

    LogService.i('recording_stopped wav=$path');

    if (_activeModel == null) {
      _setStatus(AppStatus.error, '尚未选择模型');
      return;
    }

    _isBusy = true;
    notifyListeners();

    try {
      final rawText = await _sherpaOnnxService.recognize(path);
      _previewText = rawText;
      notifyListeners();
      LogService.i('asr_raw len=${rawText.length}');

      final corrected = await _applyCorrection(rawText);
      _previewText = corrected;
      notifyListeners();
      LogService.i('asr_corrected len=${corrected.length}');
      await _injectText(corrected);
      LogService.i('inject_ok');
      await _historyStore?.addEntry(
        HistoryEntry(
          text: corrected,
          createdAt: DateTime.now(),
          corrected: _settings.correctionEnabled,
        ),
      );
      _history = await _historyStore?.load() ?? [];
      _setStatus(AppStatus.done, null);
      _scheduleHide();
    } catch (error) {
      LogService.e('stopRecording_failed', error: error);
      final message = error.toString();
      _setStatus(AppStatus.error, message);
      _previewText ??= message;
      notifyListeners();
      if (message.contains('辅助功能') || message.contains('输入监控')) {
        await openSettings();
      }
    } finally {
      _isBusy = false;
      await _trayService.updateState(
        isRecording: false,
        correctionEnabled: _settings.correctionEnabled,
      );
    }
  }

  Future<void> toggleCorrection() async {
    _settings = _settings.copyWith(
      correctionEnabled: !_settings.correctionEnabled,
    );
    await _settingsStore.save(_settings);
    await _trayService.updateState(
      isRecording: _status == AppStatus.recording,
      correctionEnabled: _settings.correctionEnabled,
    );
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    final next = _settings.themeMode == 'dark' ? 'light' : 'dark';
    _settings = _settings.copyWith(themeMode: next);
    await _settingsStore.save(_settings);
    notifyListeners();
  }

  Future<void> selectModel(InstalledModel model) async {
    _activeModel = model;
    _settings = _settings.copyWith(activeModelId: model.id);
    await _settingsStore.save(_settings);
    await _loadModel(model);
    notifyListeners();
  }

  Future<void> uninstallModel(InstalledModel model) async {
    if (_isBusy) {
      return;
    }
    _isBusy = true;
    _downloadError = null;
    notifyListeners();
    try {
      await _modelManager.uninstall(model);
      _installedModels = await _modelManager.listInstalled();

      if (_settings.activeModelId == model.id) {
        _settings = _settings.copyWith(activeModelId: null);
        await _settingsStore.save(_settings);
        _activeModel = null;
        _sherpaOnnxService.dispose();
      }
      notifyListeners();
    } catch (error) {
      _downloadError = '模型删除失败：$error';
      notifyListeners();
      rethrow;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> downloadModel(ModelEntry entry) async {
    if (_downloadingModelId != null) {
      return false;
    }
    _isBusy = true;
    _downloadingModelId = entry.id;
    _downloadProgress = 0;
    _downloadError = null;
    notifyListeners();
    try {
      final model = await _modelManager.install(
        entry,
        onProgress: (progress) {
          _downloadProgress = progress;
          notifyListeners();
        },
      );
      _installedModels = await _modelManager.listInstalled();
      if (_activeModel == null) {
        _activeModel = model;
        _settings = _settings.copyWith(activeModelId: model.id);
        await _settingsStore.save(_settings);
      }
      if (_activeModel?.id == model.id) {
        await _loadModel(model);
      }
      notifyListeners();
      return true;
    } catch (error) {
      _downloadError = '模型下载失败：$error';
      notifyListeners();
      return false;
    } finally {
      _isBusy = false;
      _downloadingModelId = null;
      _downloadProgress = null;
      notifyListeners();
    }
  }

  Future<void> updateSettings(AppSettings updated) async {
    _settings = updated;
    await _settingsStore.save(_settings);
    _historyStore = HistoryStore(retentionDays: _settings.historyDays);
    _history = await _historyStore!.load();

    if (!_hotkeySuspended) {
      await _registerHotkey();
    }

    if (_activeModel != null) {
      await _extractRuntimeIfNeeded();
      await _loadModel(_activeModel!);
    }

    await _trayService.updateState(
      isRecording: _status == AppStatus.recording,
      correctionEnabled: _settings.correctionEnabled,
    );
    notifyListeners();
  }

  Future<void> testApiConnection(AppSettings candidate) async {
    await _correctionService.testConnection(candidate);
  }

  Future<bool> downloadRuntime() async {
    if (_runtimeDownloadProgress != null) {
      return false;
    }
    _runtimeDownloadProgress = 0;
    _runtimeDownloadError = null;
    notifyListeners();

    final runtimeDir = await _ensureRuntimeDir();
    _settings = _settings.copyWith(nativeLibraryPath: runtimeDir.path);
    await _settingsStore.save(_settings);
    final archiveFile = File(
      path.join(runtimeDir.path, 'sherpa-onnx-runtime.tar.bz2'),
    );
    const url =
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.12.23/'
        'sherpa-onnx-v1.12.23-osx-universal2-shared.tar.bz2';

    try {
      await _downloadFile(
        url,
        archiveFile,
        onProgress: (progress) {
          _runtimeDownloadProgress = progress;
          notifyListeners();
        },
      );
      await _extractRuntimeArchive(archiveFile.path, runtimeDir.path);
      final resolved = _sherpaOnnxService.resolveRuntimeDirectory(
        runtimeDir.path,
      );
      if (resolved != null) {
        _settings = _settings.copyWith(nativeLibraryPath: resolved);
        await _settingsStore.save(_settings);
      }
      await _resolveRuntimePath();
      if (!hasRuntimeLibrary) {
        _runtimeDownloadError = '运行库解压完成但仍未检测到，请确认目录：${runtimeDir.path}';
        return false;
      }
      return true;
    } catch (error) {
      _runtimeDownloadError = '运行库下载失败：$error';
      return false;
    } finally {
      _runtimeDownloadProgress = null;
      notifyListeners();
    }
  }

  Future<void> reloadRuntime() async {
    await _resolveRuntimePath();
    notifyListeners();
  }

  Future<void> reloadInstalledModels() async {
    _installedModels = await _modelManager.listInstalled();
    if (_installedModels.isEmpty) {
      _activeModel = null;
      notifyListeners();
      return;
    }
    final activeId = _settings.activeModelId;
    final selected = _installedModels
        .where((model) => model.id == activeId)
        .cast<InstalledModel?>()
        .firstWhere((model) => model != null, orElse: () => null);
    if (selected == null) {
      _activeModel = _installedModels.first;
      _settings = _settings.copyWith(activeModelId: _activeModel!.id);
      await _settingsStore.save(_settings);
    } else {
      _activeModel = selected;
    }
    notifyListeners();
  }

  Future<void> suspendHotkey() async {
    if (_smokeMode) {
      return;
    }
    if (_hotkeySuspended) {
      return;
    }
    _hotkeySuspended = true;
    await _hotkeyService.unregister();
  }

  Future<void> resumeHotkey() async {
    if (_smokeMode) {
      return;
    }
    if (!_hotkeySuspended) {
      return;
    }
    _hotkeySuspended = false;
    await _registerHotkey();
  }

  Future<bool> checkAccessibilityPermission() async {
    return _textInjector.hasAccessibilityPermission();
  }

  Future<bool> requestAccessibilityPermission() async {
    return _textInjector.requestAccessibilityPermission();
  }

  Future<void> clearHistory() async {
    await _historyStore?.clear();
    _history = [];
    notifyListeners();
  }

  List<ModelEntry> get modelCatalog => ModelCatalog.entries;

  void _setStatus(AppStatus status, String? errorMessage) {
    _status = status;
    _errorMessage = errorMessage;
    notifyListeners();
  }

  Future<void> _loadModel(InstalledModel model) async {
    try {
      await _extractRuntimeIfNeeded();
      await _sherpaOnnxService.loadModel(
        model,
        nativeLibraryPath: _settings.nativeLibraryPath,
      );
    } catch (error) {
      final message = error.toString();
      if (message.contains('sherpa-onnx')) {
        _setStatus(
          AppStatus.error,
          '未找到 sherpa-onnx 运行库（这是识别引擎，不是模型），请在设置中填写运行库路径，'
          '或将 libsherpa-onnx-c-api.dylib 放到 runtime/sherpa-onnx/macos。'
          '可从 https://github.com/k2-fsa/sherpa-onnx/releases 下载',
        );
        await _promptRuntimeDownload();
        return;
      }
      _setStatus(AppStatus.error, '加载模型失败：$error');
    }
  }

  Future<void> _extractRuntimeIfNeeded() async {
    if (!Platform.isMacOS) {
      return;
    }
    final runtimeDirs = <Directory>[
      Directory(
        path.join(Directory.current.path, 'runtime', 'sherpa-onnx', 'macos'),
      ),
    ];
    final supportDir = await _ensureRuntimeDir();
    if (supportDir.path != runtimeDirs.first.path) {
      runtimeDirs.add(supportDir);
    }
    final hasRuntime = _sherpaOnnxService.hasRuntimeLibrary(
      _settings.nativeLibraryPath,
    );
    if (hasRuntime) {
      return;
    }
    for (final runtimeDir in runtimeDirs) {
      if (!runtimeDir.existsSync()) {
        continue;
      }
      final archives = runtimeDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.tar.bz2'))
          .toList();
      if (archives.isEmpty) {
        continue;
      }
      try {
        await _extractRuntimeArchive(archives.first.path, runtimeDir.path);
        await _resolveRuntimePath();
      } catch (_) {
        continue;
      }
    }
  }

  Future<void> _extractRuntimeArchive(
    String archivePath,
    String outputDir,
  ) async {
    final tarPath = '$archivePath.tar';
    final inputStream = InputFileStream(archivePath);
    final outputStream = OutputFileStream(tarPath);
    final decoder = BZip2Decoder();
    final ok = decoder.decodeStream(inputStream, outputStream);
    await outputStream.close();
    inputStream.close();
    if (!ok) {
      throw Exception('运行库解压失败');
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
    await _promoteRuntimeLibraries(outputDir);
    try {
      await File(tarPath).delete();
    } catch (_) {
      return;
    }
  }

  Future<void> _promoteRuntimeLibraries(String outputDir) async {
    final root = Directory(outputDir);
    if (!root.existsSync()) {
      return;
    }
    final candidates = root.listSync(recursive: true).whereType<File>().where((
      file,
    ) {
      final name = path.basename(file.path);
      return name == 'libsherpa-onnx-c-api.dylib' ||
          name.startsWith('libonnxruntime');
    }).toList();
    for (final file in candidates) {
      final target = path.join(outputDir, path.basename(file.path));
      if (File(target).existsSync()) {
        continue;
      }
      try {
        await file.copy(target);
      } catch (_) {
        continue;
      }
    }
  }

  Future<void> _resolveRuntimePath() async {
    if (!Platform.isMacOS) {
      return;
    }
    final configured = _settings.nativeLibraryPath;
    if (configured != null && configured.isNotEmpty) {
      if (_sherpaOnnxService.hasRuntimeLibrary(configured)) {
        return;
      }
    }
    final resolved = _sherpaOnnxService.resolveRuntimeDirectory(configured);
    if (resolved != null) {
      _settings = _settings.copyWith(nativeLibraryPath: resolved);
      await _settingsStore.save(_settings);
      return;
    }
    final runtimeDir = await _ensureRuntimeDir();
    if (_sherpaOnnxService.hasRuntimeLibrary(runtimeDir.path)) {
      _settings = _settings.copyWith(nativeLibraryPath: runtimeDir.path);
      await _settingsStore.save(_settings);
    }
  }

  Future<void> _registerHotkey() async {
    try {
      await _hotkeyService.register(
        _settings.hotkey,
        onKeyDown: (_) => startRecording(),
        onKeyUp: (_) => stopRecording(),
      );
    } catch (error) {
      _setStatus(AppStatus.error, '热键注册失败：$error');
    }
  }

  Future<Directory> _ensureRuntimeDir() async {
    final base = await getApplicationSupportDirectory();
    final platformDir = Platform.isMacOS
        ? 'macos'
        : Platform.isWindows
        ? 'windows'
        : 'linux';
    final dir = Directory(
      path.join(base.path, 'runtime', 'sherpa-onnx', platformDir),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _downloadFile(
    String url,
    File output, {
    void Function(double progress)? onProgress,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }
    final total = response.contentLength;
    final sink = output.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0) {
          onProgress?.call(received / total);
        }
      }
    } finally {
      await sink.flush();
      await sink.close();
      client.close(force: true);
    }
  }

  Future<void> _promptRuntimeDownload() async {
    if (_didPromptRuntimeDownload || !Platform.isMacOS) {
      return;
    }
    _didPromptRuntimeDownload = true;
    try {
      await Process.run('open', [
        'https://github.com/k2-fsa/sherpa-onnx/releases',
      ]);
    } catch (_) {
      return;
    }
  }

  Future<String> _applyCorrection(String text) async {
    if (!_settings.correctionEnabled) {
      return text;
    }
    if (_settings.apiKey.trim().isEmpty) {
      return text;
    }
    _setStatus(AppStatus.correcting, null);
    LogService.i(
      'correction_start baseUrl=${_settings.apiBaseUrl} model=${_settings.apiModel} provider=${_settings.apiProvider}',
    );
    try {
      return await _correctionService.correctText(text, _settings);
    } catch (error, stackTrace) {
      LogService.e(
        'correction_failed_fallback_raw',
        error: error,
        stackTrace: stackTrace,
      );
      return text;
    }
  }

  Future<void> _injectText(String text) async {
    final mode = _settings.correctionEnabled
        ? InjectionMode.paste
        : _settings.injectionMode;
    if (mode == InjectionMode.paste) {
      final previous = await Clipboard.getData('text/plain');
      await Clipboard.setData(ClipboardData(text: text));
      var keepClipboard = false;
      try {
        await _textInjector.pasteText(text);
        await Future.delayed(const Duration(milliseconds: 120));
      } on PlatformException catch (error) {
        if (error.code == 'NOT_TRUSTED') {
          keepClipboard = true;
          throw Exception('缺少辅助功能或输入监控权限，已复制到剪贴板，请手动粘贴');
        }
        throw Exception(_mapInjectionError(error));
      } finally {
        if (!keepClipboard) {
          final previousText = previous?.text;
          if (previousText != null) {
            await Clipboard.setData(ClipboardData(text: previousText));
          }
        }
      }
      return;
    }
    try {
      await _textInjector.typeText(text);
    } on PlatformException catch (error) {
      if (error.code == 'NOT_TRUSTED') {
        await Clipboard.setData(ClipboardData(text: text));
        throw Exception('缺少辅助功能或输入监控权限，已复制到剪贴板，请手动粘贴');
      }
      throw Exception(_mapInjectionError(error));
    }
  }

  String _mapInjectionError(PlatformException error) {
    switch (error.code) {
      case 'NOT_TRUSTED':
        return '缺少辅助功能或输入监控权限，请在系统设置 -> 隐私与安全性中启用';
      case 'EVENT_SOURCE':
        return '系统输入事件不可用';
      case 'INVALID_ARGUMENTS':
        return '输入参数无效';
      case 'WINDOW_RELEASED':
        return '窗口未就绪';
      case 'ENCODING':
        return '文本编码转换失败';
      case 'CLIPBOARD':
        return '写入剪贴板失败';
      case 'INPUT':
        return '发送输入事件失败';
      default:
        return error.message ?? '文本注入失败';
    }
  }

  void _onAmplitude(double value) {
    if (_status != AppStatus.recording) {
      return;
    }
    final updated = List<double>.from(_waveform);
    updated.removeAt(0);
    updated.add(value);
    _waveform = updated;
    notifyListeners();
  }

  Future<void> _openPanel(String route, Size size) async {
    _panelStack.add(size);
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _panelStack.removeLast();
      return;
    }

    // Reduce visual "flash" during window style/size transition.
    await windowManager.hide();
    await _preparePanelWindow(size);

    final pushed = navigator.pushNamed(route);
    // Give the route a moment to build before showing the window.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await _showWindow(focus: true);

    try {
      await pushed;
    } finally {
      if (_panelStack.isNotEmpty) {
        _panelStack.removeLast();
      }
      if (_panelStack.isNotEmpty) {
        await windowManager.hide();
        await _preparePanelWindow(_panelStack.last);
        await _showWindow(focus: true);
      } else {
        await windowManager.hide();
        await _prepareFloatingWindow();
        await _showWindow(focus: false);
      }
    }
  }

  Future<void> _preparePanelWindow(Size size) async {
    await windowManager.setAlwaysOnTop(false);
    await windowManager.setSkipTaskbar(false);
    await windowManager.setResizable(true);
    await windowManager.setHasShadow(true);
    await windowManager.setBackgroundColor(const Color(0xFFF5F5F7));
    await windowManager.setTitleBarStyle(
      TitleBarStyle.hidden,
      windowButtonVisibility: false,
    );
    await windowManager.setMinimumSize(_panelMinSize);
    await windowManager.setMaximumSize(_panelMaxSize);
    await windowManager.setSize(size);
    await windowManager.center();
    await _setWindowCornerRadius(0);
  }

  Future<void> _prepareFloatingWindow() async {
    // Order matters: style first, then transparency, then size
    await windowManager.setTitleBarStyle(
      TitleBarStyle.hidden,
      windowButtonVisibility: false,
    );
    await windowManager.setBackgroundColor(Colors.transparent);
    await windowManager.setHasShadow(false);
    await windowManager.setAlwaysOnTop(true);
    await windowManager.setSkipTaskbar(true);
    await windowManager.setResizable(false);
    await windowManager.setMinimumSize(_floatingSize);
    await windowManager.setMaximumSize(_floatingSize);
    await windowManager.setSize(_floatingSize);
    await windowManager.setAlignment(Alignment.bottomRight);
    // Delay to ensure layer is ready before applying corner radius
    await Future.delayed(const Duration(milliseconds: 50));
    await _setWindowCornerRadius(_floatingSize.height / 2);
  }

  Future<void> _setWindowCornerRadius(double radius) async {
    try {
      await _windowChannel.invokeMethod('setCornerRadius', radius);
    } catch (_) {
      return;
    }
  }

  Future<void> _showWindow({required bool focus}) async {
    await windowManager.show();
    if (focus) {
      await windowManager.focus();
    }
  }

  void _scheduleHide() {
    Future.delayed(const Duration(seconds: 2), () {
      if (_status == AppStatus.done) {
        _setStatus(AppStatus.idle, null);
        // Keep the floating window visible so users can always re-trigger
        // recording, and avoid "disappeared" confusion.
      }
    });
  }

  Future<void> disposeController() async {
    if (!_smokeMode) {
      try {
        await _trayService.dispose();
      } catch (_) {
        // ignore
      }
      try {
        await _hotkeyService.unregister();
      } catch (_) {
        // ignore
      }
    }
    await _audioRecorderService.dispose();
    _sherpaOnnxService.dispose();
  }
}
