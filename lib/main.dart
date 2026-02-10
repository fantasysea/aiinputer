import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app/app.dart';
import 'app/app_controller.dart';
import 'services/asr/model_manager.dart';
import 'services/asr/sherpa_onnx_service.dart';
import 'services/audio_recorder_service.dart';
import 'services/correction_service.dart';
import 'services/hotkey_service.dart';
import 'services/inject/text_injector.dart';
import 'services/log_service.dart';
import 'services/storage/settings_store.dart';
import 'services/tray_service.dart';

class _WindowCloseListener extends WindowListener {
  _WindowCloseListener(this.controller);

  final AppController controller;

  @override
  void onWindowClose() async {
    final navigator = controller.navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return;
    }
    await windowManager.hide();
  }
}

Future<void> main() async {
  await runZonedGuarded(
    () async {
      const smokeMode = bool.fromEnvironment('AIYI_SMOKE', defaultValue: false);

      BindingBase.debugZoneErrorsAreFatal = !smokeMode;
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        LogService.e(
          'FlutterError: ${details.exceptionAsString()}',
          stackTrace: details.stack,
        );
      };

      // Ensure log file path is initialized early.
      LogService.i('app_start');

      await windowManager.ensureInitialized();

      final windowOptions = smokeMode
          ? const WindowOptions(
              size: Size(920, 720),
              minimumSize: Size(720, 520),
              center: true,
              backgroundColor: Color(0xFFFFFFFF),
              skipTaskbar: false,
              titleBarStyle: TitleBarStyle.normal,
            )
          : const WindowOptions(
              size: Size(240, 64),
              minimumSize: Size(240, 64),
              maximumSize: Size(240, 64),
              center: true,
              backgroundColor: Colors.transparent,
              skipTaskbar: true,
              titleBarStyle: TitleBarStyle.hidden,
            );

      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        if (smokeMode) {
          await windowManager.setResizable(true);
          await windowManager.setAlwaysOnTop(false);
          await windowManager.setHasShadow(true);
          await windowManager.setSkipTaskbar(false);
          await windowManager.setBackgroundColor(const Color(0xFFFFFFFF));
        } else {
          await windowManager.setResizable(false);
          await windowManager.setAlwaysOnTop(true);
          await windowManager.setHasShadow(false);
          await windowManager.setSkipTaskbar(true);
          await windowManager.setBackgroundColor(Colors.transparent);
        }
        await windowManager.show();
        if (smokeMode) {
          await windowManager.focus();
        }
      });

      late final AppController controller;
      final trayService = TrayService(
        onShowFloatingWindow: () => controller.showFloatingWindow(),
        onStartRecording: () => controller.startRecording(),
        onStopRecording: () => controller.stopRecording(),
        onToggleCorrection: () => controller.toggleCorrection(),
        onOpenModelManager: () => controller.openModelManager(),
        onOpenHistory: () => controller.openHistory(),
        onOpenSettings: () => controller.openSettings(),
        onExit: () async {
          await controller.disposeController();
          await windowManager.setPreventClose(false);
          await windowManager.close();
        },
      );

      controller = AppController(
        settingsStore: SettingsStore(),
        modelManager: ModelManager(),
        sherpaOnnxService: SherpaOnnxService(),
        audioRecorderService: AudioRecorderService(),
        correctionService: CorrectionService(),
        textInjector: TextInjector(),
        hotkeyService: HotkeyService(),
        trayService: trayService,
      );

      runApp(AiyiApp(controller: controller));

      // Prevent the app from becoming unrecoverable after the user clicks the
      // close window button: close panel -> back to floating, otherwise hide.
      await windowManager.setPreventClose(true);
      windowManager.addListener(_WindowCloseListener(controller));

      Future<void>(() async {
        try {
          if (smokeMode) {
            await controller.initializeForSmoke();
            await _runSmoke(controller);
          } else {
            await controller.initialize();
          }
        } catch (error, stackTrace) {
          LogService.e(
            'controller_initialize_failed',
            error: error,
            stackTrace: stackTrace,
          );
          FlutterError.reportError(
            FlutterErrorDetails(exception: error, stack: stackTrace),
          );
        }
      });
    },
    (error, stackTrace) {
      LogService.e('zone_uncaught_error', error: error, stackTrace: stackTrace);
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    },
  );
}

Future<void> _runSmoke(AppController controller) async {
  // Give the first frame time to build.
  await Future<void>.delayed(const Duration(milliseconds: 500));
  final navigator = controller.navigatorKey.currentState;
  if (navigator == null) {
    debugPrint('[SMOKE] navigator not ready');
    exit(2);
  }

  Future<void> visit(String routeName, {Object? arguments}) async {
    debugPrint(
      '[SMOKE] push $routeName${arguments == null ? '' : ' args=$arguments'}',
    );
    late final Future<Object?> pushed;
    try {
      pushed = navigator.pushNamed(routeName, arguments: arguments);
    } catch (error, stackTrace) {
      debugPrint('[SMOKE] push failed $routeName: $error');
      debugPrint('$stackTrace');
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (navigator.canPop()) {
      navigator.pop();
    }
    try {
      await pushed;
    } catch (_) {
      // Route may throw during build; FlutterError will report it.
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  // AppShell covers: Home + embedded History/Models/Settings tabs.
  await visit('shell', arguments: 0);
  await visit('shell', arguments: 1);
  await visit('shell', arguments: 2);
  await visit('shell', arguments: 3);

  // Also validate the standalone routes (panel mode).
  for (var i = 0; i < 6; i++) {
    await visit('settings', arguments: i);
  }
  for (var i = 0; i < 3; i++) {
    await visit('models', arguments: i);
  }
  await visit('history');

  debugPrint('[SMOKE] done');
  await controller.disposeController();
  exit(0);
}
