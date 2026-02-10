import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../app/app_controller.dart';
import '../../app/app_state.dart';
import '../../services/hotkey_service.dart';
import '../../services/log_service.dart';
import '../../services/models.dart';
import '../ui_tokens.dart';

const _primaryColor = uiPrimaryColor;
const _surfaceColor = uiSurfaceBackground;
const _cardColor = Colors.white;
const _cardBorder = uiCardBorder;
const _textPrimary = uiTextPrimary;
const _textSecondary = uiTextSecondary;
const _textMuted = uiTextMuted;

enum _PermissionType { microphone, accessibility, inputMonitoring }

enum _SettingsTab { general, api, models, permissions, runtime, about }

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.controller,
    this.initialTabIndex = 0,
  });

  final AppController controller;
  final int initialTabIndex;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _hotkeyService = HotkeyService();
  late TextEditingController _baseUrlController;
  late TextEditingController _modelController;
  late TextEditingController _apiKeyController;
  late TextEditingController _nativeLibController;

  late bool _correctionEnabled;
  late InjectionMode _injectionMode;
  late int _historyDays;
  HotKey? _hotKey;
  String _provider = 'openai';
  String? _runtimeDir;
  final FocusNode _hotkeyFocusNode = FocusNode();
  bool _isRecordingHotkey = false;
  bool _accessibilityChecked = false;
  bool _accessibilityGranted = false;
  _SettingsTab _selectedTab = _SettingsTab.general;

  static const _providers = <ApiPreset>[
    ApiPreset(
      id: 'openai',
      name: 'OpenAI',
      baseUrl: 'https://api.openai.com/v1',
      note: '标准 OpenAI 兼容接口',
      requiresGateway: false,
    ),
    ApiPreset(
      id: 'qwen',
      name: 'Qwen',
      baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
      note: '阿里云兼容接口',
      requiresGateway: false,
    ),
    ApiPreset(
      id: 'volc',
      name: '火山',
      baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
      note: '火山引擎兼容接口',
      requiresGateway: false,
    ),
    ApiPreset(
      id: 'zhipu',
      name: '智谱',
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
      note: '智谱兼容接口',
      requiresGateway: false,
    ),
    ApiPreset(
      id: 'claude',
      name: 'Claude',
      baseUrl: '',
      note: '需要 OpenAI 兼容网关',
      requiresGateway: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    final clamped = widget.initialTabIndex.clamp(
      0,
      _SettingsTab.values.length - 1,
    );
    _selectedTab = _SettingsTab.values[clamped];
    final settings = widget.controller.settings;
    _correctionEnabled = settings.correctionEnabled;
    _injectionMode = settings.injectionMode;
    _historyDays = settings.historyDays;
    _provider = settings.apiProvider;

    _baseUrlController = TextEditingController(text: settings.apiBaseUrl);
    _modelController = TextEditingController(text: settings.apiModel);
    _apiKeyController = TextEditingController(text: settings.apiKey);
    _nativeLibController = TextEditingController(
      text: settings.nativeLibraryPath ?? '',
    );
    _hotKey = _hotkeyService.parseHotKey(settings.hotkey);
    widget.controller.suspendHotkey();
    _resolveRuntimeDir();
    _refreshAccessibilityStatus();
  }

  @override
  void dispose() {
    widget.controller.resumeHotkey();
    _hotkeyFocusNode.dispose();
    _baseUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    _nativeLibController.dispose();
    super.dispose();
  }

  Future<void> _refreshAccessibilityStatus() async {
    final granted = await widget.controller.checkAccessibilityPermission();
    if (!mounted) return;
    setState(() {
      _accessibilityChecked = true;
      _accessibilityGranted = granted;
    });
  }

  Future<void> _resolveRuntimeDir() async {
    try {
      final base = await getApplicationSupportDirectory();
      final platformDir = Platform.isMacOS
          ? 'macos'
          : Platform.isWindows
          ? 'windows'
          : 'linux';
      final dir = path.join(base.path, 'runtime', 'sherpa-onnx', platformDir);
      if (!mounted) return;
      setState(() {
        _runtimeDir = dir;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: _surfaceColor,
          body: Row(
            children: [
              _buildSidebar(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Container(
                    key: ValueKey(_selectedTab),
                    padding: const EdgeInsets.all(28),
                    child: _buildContent(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FC),
        border: Border(
          right: BorderSide(color: Colors.black.withAlpha(10), width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Text(
              '设置中心',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              '偏好与功能配置',
              style: TextStyle(fontSize: 12, color: _textMuted),
            ),
          ),
          _buildTabItem(_SettingsTab.general, '通用', Icons.tune),
          _buildTabItem(_SettingsTab.api, 'API', Icons.cloud),
          _buildTabItem(_SettingsTab.models, '模型', Icons.bolt),
          _buildTabItem(_SettingsTab.permissions, '权限', Icons.security),
          _buildTabItem(_SettingsTab.runtime, '运行库', Icons.memory),
          _buildTabItem(_SettingsTab.about, '关于', Icons.info),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saveSettings,
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text(
                  '保存更改',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(_SettingsTab tab, String label, IconData icon) {
    final isSelected = _selectedTab == tab;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = tab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFE8F0FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? _primaryColor.withAlpha(30)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isSelected
                      ? _primaryColor.withAlpha(20)
                      : const Color(0xFFF0F2F7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: isSelected ? _primaryColor : _textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? _textPrimary : _textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_selectedTab) {
      case _SettingsTab.general:
        return _buildGeneralTab();
      case _SettingsTab.api:
        return _buildApiTab();
      case _SettingsTab.models:
        return _buildModelsTab();
      case _SettingsTab.permissions:
        return _buildPermissionsTab();
      case _SettingsTab.runtime:
        return _buildRuntimeTab();
      case _SettingsTab.about:
        return _buildAboutTab();
    }
  }

  Widget _buildHeader(String title, {String? subtitle}) {
    final routeName = ModalRoute.of(context)?.settings.name;
    final isStandaloneRoute = routeName == 'settings';

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: _textMuted),
          ),
        ],
      ],
    );

    if (!isStandaloneRoute) {
      return titleBlock;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close, size: 16),
          label: const Text('关闭'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            side: const BorderSide(color: _cardBorder),
            foregroundColor: _textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    String? description,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description,
              style: const TextStyle(fontSize: 13, color: _textSecondary),
            ),
          ],
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildGeneralTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('通用设置', subtitle: '热键、输入与历史记录管理'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '快捷键',
            description: '按下快捷键开始或停止录音',
            child: RawKeyboardListener(
              focusNode: _hotkeyFocusNode,
              onKey: _handleHotkeyKey,
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _startHotkeyRecording,
                    icon: Icon(
                      _isRecordingHotkey
                          ? Icons.fiber_manual_record
                          : Icons.keyboard,
                      size: 18,
                    ),
                    label: Text(_isRecordingHotkey ? '录制中...按Esc取消' : '录制快捷键'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _isRecordingHotkey
                          ? const Color(0xFFDC2626)
                          : _primaryColor,
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (_hotKey != null) HotKeyVirtualView(hotKey: _hotKey!),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _buildSectionCard(
            title: '输入方式',
            description: '无纠错时的文本注入方式',
            child: DropdownButtonFormField<InjectionMode>(
              value: _injectionMode,
              decoration: _inputDecoration('选择输入方式'),
              items: const [
                DropdownMenuItem(
                  value: InjectionMode.type,
                  child: Text('逐字输入'),
                ),
                DropdownMenuItem(
                  value: InjectionMode.paste,
                  child: Text('一次性粘贴'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _injectionMode = value);
                }
              },
            ),
          ),
          const SizedBox(height: 20),
          _buildSectionCard(
            title: '历史记录',
            description: '识别历史保留天数',
            child: DropdownButtonFormField<int>(
              value: _historyDays,
              decoration: _inputDecoration('保留天数'),
              items: const [
                DropdownMenuItem(value: 7, child: Text('7 天')),
                DropdownMenuItem(value: 30, child: Text('30 天')),
                DropdownMenuItem(value: 90, child: Text('90 天')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _historyDays = value);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiTab() {
    final selectedProvider = _providers.firstWhere(
      (provider) => provider.id == _provider,
      orElse: () => _providers.first,
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('API 配置', subtitle: '纠错服务与模型设置'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '自动纠错',
            description: '使用 LLM 对语音识别结果进行智能纠错',
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _correctionEnabled ? '已开启' : '已关闭',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _correctionEnabled
                          ? const Color(0xFF059669)
                          : _textSecondary,
                    ),
                  ),
                ),
                Switch(
                  value: _correctionEnabled,
                  onChanged: (value) {
                    setState(() => _correctionEnabled = value);
                  },
                  activeColor: const Color(0xFF34C759),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSectionCard(
            title: 'API 供应商',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  value: _provider,
                  decoration: _inputDecoration('选择供应商'),
                  items: _providers
                      .map(
                        (provider) => DropdownMenuItem(
                          value: provider.id,
                          child: Text(provider.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    final preset = _providers.firstWhere(
                      (item) => item.id == value,
                    );
                    setState(() {
                      _provider = preset.id;
                      if (preset.baseUrl.isNotEmpty) {
                        _baseUrlController.text = preset.baseUrl;
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  selectedProvider.note,
                  style: const TextStyle(fontSize: 12, color: _textMuted),
                ),
                if (selectedProvider.requiresGateway) ...[
                  const SizedBox(height: 6),
                  const Text(
                    '需要配置 OpenAI 兼容网关地址',
                    style: TextStyle(fontSize: 12, color: Color(0xFFB45309)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSectionCard(
            title: '接口信息',
            child: Column(
              children: [
                _buildTextField(
                  'Base URL',
                  _baseUrlController,
                  keyboardType: TextInputType.url,
                  hintText: 'https://api.example.com/v1',
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  '纠错模型',
                  _modelController,
                  hintText: '例如：gpt-4o-mini / qwen-max',
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  'API Key',
                  _apiKeyController,
                  obscure: true,
                  hintText: '输入密钥',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelsTab() {
    final installedCount = widget.controller.installedModels.length;
    final activeModelName = widget.controller.activeModel?.name ?? '尚未选择';
    final installedModels = widget.controller.installedModels;
    final activeId =
        installedModels.any(
          (model) => model.id == widget.controller.activeModel?.id,
        )
        ? widget.controller.activeModel?.id
        : null;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('模型管理', subtitle: '切换与管理本地模型'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '当前模型',
            description: installedModels.isEmpty
                ? '暂无已安装模型'
                : '已安装 $installedCount 个模型',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (installedModels.isEmpty)
                  Text(
                    '当前模型：$activeModelName',
                    style: const TextStyle(fontSize: 14, color: _textPrimary),
                  )
                else
                  DropdownButtonFormField<String>(
                    value: activeId,
                    decoration: _inputDecoration('选择模型'),
                    hint: const Text('选择模型'),
                    items: installedModels
                        .map(
                          (model) => DropdownMenuItem(
                            value: model.id,
                            child: Text(model.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) async {
                      if (value == null) return;
                      final selected = installedModels.firstWhere(
                        (model) => model.id == value,
                      );
                      await widget.controller.selectModel(selected);
                      if (mounted) {
                        _showMessage('已切换模型');
                      }
                    },
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 180,
                  height: 40,
                  child: FilledButton.icon(
                    onPressed: widget.controller.openModelManager,
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('打开模型管理'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionsTab() {
    final statusText = _accessibilityChecked
        ? (_accessibilityGranted ? '已授权' : '未授权')
        : '检测中';
    final statusColor = _accessibilityGranted
        ? const Color(0xFF059669)
        : const Color(0xFFDC2626);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('权限管理', subtitle: '确保系统权限完整可用'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '辅助功能',
            description: '用于发送输入事件与文本注入',
            child: Row(
              children: [
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    try {
                      await widget.controller.requestAccessibilityPermission();
                      await _refreshAccessibilityStatus();
                      if (!mounted) return;
                      if (_accessibilityGranted) {
                        _showMessage('辅助功能权限已授权');
                        return;
                      }
                      _showMessage('未获得辅助功能权限，请在系统设置中手动开启');
                      await _openSystemSettings(_PermissionType.accessibility);
                    } catch (error) {
                      _showMessage('请求辅助功能权限失败：$error');
                    }
                  },
                  child: const Text('检测/请求权限'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: '其他权限',
            description: '快速跳转到系统设置',
            child: Column(
              children: [
                _buildPermissionRow(
                  title: '麦克风权限',
                  onPressed: () =>
                      _openSystemSettings(_PermissionType.microphone),
                ),
                const SizedBox(height: 12),
                _buildPermissionRow(
                  title: '输入监控',
                  onPressed: () =>
                      _openSystemSettings(_PermissionType.inputMonitoring),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuntimeTab() {
    final runtimeReady = widget.controller.hasRuntimeLibrary;
    final runtimeLabel = runtimeReady ? '运行库已就绪' : '运行库未检测到';
    final runtimeColor = runtimeReady
        ? const Color(0xFF059669)
        : const Color(0xFFDC2626);
    final runtimePath =
        widget.controller.settings.nativeLibraryPath ?? _runtimeDir ?? '-';
    final resolvedPath = widget.controller.resolvedRuntimePath ?? '未检测到';
    final runtimeProgress = widget.controller.runtimeDownloadProgress;
    final runtimeError = widget.controller.runtimeDownloadError;
    final isDownloading = widget.controller.isRuntimeDownloading;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('运行库设置', subtitle: '离线识别引擎依赖库'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '运行库状态',
            description: '运行库是离线识别引擎，不是模型',
            child: Row(
              children: [
                Icon(
                  runtimeReady ? Icons.check_circle : Icons.error,
                  color: runtimeColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  runtimeLabel,
                  style: TextStyle(
                    fontSize: 13,
                    color: runtimeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: '路径信息',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('当前路径', runtimePath),
                const SizedBox(height: 8),
                _buildInfoRow('检测到', resolvedPath),
                const SizedBox(height: 12),
                _buildTextField(
                  'sherpa-onnx 库路径',
                  _nativeLibController,
                  hintText: '留空则使用默认路径',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: '运行库操作',
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _openRuntimeFolder,
                  icon: const Icon(Icons.folder_open, size: 16),
                  label: const Text('打开目录'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: isDownloading
                      ? null
                      : () async {
                          final ok = await widget.controller.downloadRuntime();
                          if (!mounted) return;
                          _showMessage(ok ? '运行库下载完成' : '运行库下载失败');
                        },
                  icon: isDownloading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download, size: 16),
                  label: Text(isDownloading ? '下载中...' : '下载运行库'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          if (runtimeProgress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: runtimeProgress),
          ],
          if (runtimeError != null) ...[
            const SizedBox(height: 8),
            Text(
              runtimeError,
              style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAboutTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('关于', subtitle: '爱依 · AI 语音输入法'),
          const SizedBox(height: 24),
          _buildSectionCard(
            title: '版本信息',
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.mic, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '爱依',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'v1.0.0',
                      style: TextStyle(fontSize: 13, color: _textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: '技术栈',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTechItem('Flutter', '跨平台 UI 框架'),
                const SizedBox(height: 10),
                _buildTechItem('sherpa-onnx', '离线语音识别引擎'),
                const SizedBox(height: 10),
                _buildTechItem('LLM API', '智能纠错服务'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: '运行日志',
            description: '用于排查识别/纠错/注入问题',
            child: FutureBuilder<String?>(
              future: LogService.logFilePath(),
              builder: (context, snapshot) {
                final filePath = snapshot.data;
                final folder = filePath == null ? null : path.dirname(filePath);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      filePath ?? '日志路径未就绪',
                      style: const TextStyle(fontSize: 12, color: _textMuted),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: folder == null
                              ? null
                              : () async {
                                  try {
                                    await Process.run('open', [folder]);
                                  } catch (error) {
                                    _showMessage('打开日志目录失败：$error');
                                  }
                                },
                          icon: const Icon(Icons.folder_open, size: 16),
                          label: const Text('打开目录'),
                        ),
                        const SizedBox(width: 10),
                        TextButton(
                          onPressed: filePath == null
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: filePath),
                                  );
                                  _showMessage('已复制日志路径');
                                },
                          child: const Text('复制路径'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionRow({
    required String title,
    required VoidCallback onPressed,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 14, color: _textPrimary),
          ),
        ),
        TextButton(onPressed: onPressed, child: const Text('打开')),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: _textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, color: _textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildTechItem(String name, String description) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: _primaryColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          name,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: _textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          description,
          style: const TextStyle(fontSize: 13, color: _textSecondary),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      filled: true,
      fillColor: const Color(0xFFF7F8FB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    bool obscure = false,
    TextInputType? keyboardType,
    String? hintText,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 14),
      decoration: _inputDecoration(label).copyWith(hintText: hintText),
    );
  }

  void _startHotkeyRecording() {
    setState(() => _isRecordingHotkey = true);
    _hotkeyFocusNode.requestFocus();
  }

  void _handleHotkeyKey(RawKeyEvent event) {
    if (!_isRecordingHotkey) {
      return;
    }
    if (event is RawKeyUpEvent) {
      return;
    }
    if (event is RawKeyDownEvent && event.repeat) {
      return;
    }

    final logicalKey = event.logicalKey;
    if (logicalKey == LogicalKeyboardKey.escape) {
      setState(() => _isRecordingHotkey = false);
      _hotkeyFocusNode.unfocus();
      return;
    }
    if (_isModifierLogicalKey(logicalKey)) {
      return;
    }

    final modifiers = <HotKeyModifier>[
      if (event.isAltPressed) HotKeyModifier.alt,
      if (event.isControlPressed) HotKeyModifier.control,
      if (event.isShiftPressed) HotKeyModifier.shift,
      if (event.isMetaPressed) HotKeyModifier.meta,
    ];

    // Global hotkey without modifiers is usually a bad experience because it
    // conflicts with normal typing. Encourage modifier usage for printable keys.
    if (modifiers.isEmpty && logicalKey.keyLabel.isNotEmpty) {
      _showMessage('建议使用组合键作为全局快捷键（例如 Option+Space）');
      return;
    }

    setState(() {
      _hotKey = HotKey(
        key: logicalKey,
        modifiers: modifiers,
        scope: HotKeyScope.system,
      );
      _isRecordingHotkey = false;
    });
    _hotkeyFocusNode.unfocus();
  }

  bool _isModifierLogicalKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight;
  }

  Future<void> _openSystemSettings(_PermissionType type) async {
    final target = _resolveSettingsTarget(type);
    if (target == null) {
      _showMessage('当前平台暂不支持自动跳转');
      return;
    }
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [target]);
        return;
      }
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', target]);
        return;
      }
      _showMessage('当前平台暂不支持自动跳转');
    } catch (error) {
      _showMessage('打开系统设置失败: $error');
    }
  }

  Future<void> _openRuntimeFolder() async {
    final folder = _runtimeDir;
    if (folder == null) {
      _showMessage('运行库目录尚未准备好');
      return;
    }
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [folder]);
        return;
      }
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', folder]);
        return;
      }
      _showMessage('当前平台暂不支持自动打开');
    } catch (error) {
      _showMessage('打开运行库目录失败: $error');
    }
  }

  String? _resolveSettingsTarget(_PermissionType type) {
    if (Platform.isMacOS) {
      switch (type) {
        case _PermissionType.microphone:
          return 'x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone';
        case _PermissionType.accessibility:
          return 'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility';
        case _PermissionType.inputMonitoring:
          return 'x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent';
      }
    }
    if (Platform.isWindows) {
      switch (type) {
        case _PermissionType.microphone:
          return 'ms-settings:privacy-microphone';
        case _PermissionType.accessibility:
          return 'ms-settings:easeofaccess';
        case _PermissionType.inputMonitoring:
          return 'ms-settings:easeofaccess-keyboard';
      }
    }
    return null;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _saveSettings() async {
    final hotkey = _hotKey;
    if (hotkey == null) return;

    final formatted = _hotkeyService.formatHotKey(hotkey);
    final updated = widget.controller.settings.copyWith(
      correctionEnabled: _correctionEnabled,
      injectionMode: _injectionMode,
      apiBaseUrl: _baseUrlController.text.trim(),
      apiModel: _modelController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      apiProvider: _provider,
      hotkey: formatted,
      historyDays: _historyDays,
      nativeLibraryPath: _nativeLibController.text.trim().isEmpty
          ? null
          : _nativeLibController.text.trim(),
    );
    await widget.controller.updateSettings(updated);
  }
}
