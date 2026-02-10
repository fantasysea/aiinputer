import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';

class TrayService with TrayListener {
  TrayService({
    required this.onShowFloatingWindow,
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onToggleCorrection,
    required this.onOpenModelManager,
    required this.onOpenHistory,
    required this.onOpenSettings,
    required this.onExit,
  });

  final VoidCallback onShowFloatingWindow;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final VoidCallback onToggleCorrection;
  final VoidCallback onOpenModelManager;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenSettings;
  final VoidCallback onExit;

  bool _isRecording = false;
  bool _correctionEnabled = true;

  Future<void> initialize() async {
    debugPrint('[TrayService] initialize 开始');
    trayManager.addListener(this);
    final iconPath = _getAssetIconPath();
    debugPrint('[TrayService] 使用资源路径: $iconPath');
    try {
      await trayManager.setIcon(iconPath, isTemplate: Platform.isMacOS);
      debugPrint('[TrayService] setIcon 成功');
    } catch (e, stack) {
      debugPrint('[TrayService] setIcon 失败: $e');
      debugPrint('[TrayService] 堆栈: $stack');
      rethrow;
    }
    await trayManager.setToolTip('爱依');
    await _updateMenu();
    debugPrint('[TrayService] initialize 完成');
  }

  /// 返回托盘图标的资源路径（tray_manager 需要 Flutter 资源路径而非文件系统路径）
  String _getAssetIconPath() {
    // tray_manager 使用 Flutter 资源系统加载图标，需要传入资源路径
    return 'assets/tray_icon.png';
  }

  Future<void> dispose() async {
    trayManager.removeListener(this);
    await trayManager.destroy();
  }

  Future<void> updateState({
    required bool isRecording,
    required bool correctionEnabled,
  }) async {
    _isRecording = isRecording;
    _correctionEnabled = correctionEnabled;
    await _updateMenu();
  }

  @override
  void onTrayIconMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  Future<void> _updateMenu() async {
    final menu = Menu(
      items: [
        MenuItem(
          key: 'show',
          label: '显示悬浮窗',
          onClick: (_) => onShowFloatingWindow(),
        ),
        MenuItem.separator(),
        if (!_isRecording)
          MenuItem(
            key: 'start',
            label: '开始录音',
            onClick: (_) => onStartRecording(),
          )
        else
          MenuItem(
            key: 'stop',
            label: '停止录音',
            onClick: (_) => onStopRecording(),
          ),
        MenuItem.separator(),
        MenuItem.checkbox(
          key: 'correction',
          label: '自动纠错',
          checked: _correctionEnabled,
          onClick: (_) => onToggleCorrection(),
        ),
        MenuItem.separator(),
        MenuItem(
          key: 'models',
          label: '模型管理',
          onClick: (_) => onOpenModelManager(),
        ),
        MenuItem(
          key: 'history',
          label: '历史记录',
          onClick: (_) => onOpenHistory(),
        ),
        MenuItem(
          key: 'settings',
          label: '设置',
          onClick: (_) => onOpenSettings(),
        ),
        MenuItem.separator(),
        MenuItem(key: 'exit', label: '退出', onClick: (_) => onExit()),
      ],
    );
    await trayManager.setContextMenu(menu);
  }
}
