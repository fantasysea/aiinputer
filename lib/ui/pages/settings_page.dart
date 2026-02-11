import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../app/app_controller.dart';
import '../../app/app_state.dart';
import '../../services/hotkey_service.dart';
import '../../services/log_service.dart';
import '../../services/models.dart';
import '../ui_tokens.dart';

const _textPrimary = uiTextPrimary;
const _textSecondary = uiTextSecondary;
const _textMuted = uiTextMuted;

const _figmaWindowBg = Color(0xFFF5F5F5);
const _figmaSidebarBg = Color(0xFFFAFAFA);
const _figmaHairline = Color(0xFFE5E5E5);
const _figmaPrimary = Color(0xFF155DFC);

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
  late TextEditingController _systemPromptController;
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
  bool _isTestingApi = false;
  bool? _apiTestOk;
  String? _apiTestMessage;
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
    _systemPromptController = TextEditingController(
      text: settings.correctionSystemPrompt,
    );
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
    _systemPromptController.dispose();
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
          backgroundColor: _figmaWindowBg,
          body: Row(
            children: [
              _buildSidebar(),
              Expanded(
                child: Column(
                  children: [
                    _buildTopHeader(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          key: ValueKey(_selectedTab),
                          padding: const EdgeInsets.fromLTRB(32, 32, 32, 0),
                          child: _buildContent(),
                        ),
                      ),
                    ),
                    _buildBottomBar(),
                  ],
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
      width: 256,
      decoration: const BoxDecoration(
        color: _figmaSidebarBg,
        border: Border(right: BorderSide(color: _figmaHairline, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBrandHeader(),
          _buildNavSectionLabel('设置中心'),
          _buildTabItem(_SettingsTab.general, '通用'),
          _buildTabItem(_SettingsTab.api, 'API'),
          _buildTabItem(_SettingsTab.models, '模型'),
          _buildTabItem(_SettingsTab.permissions, '权限'),
          _buildTabItem(_SettingsTab.runtime, '运行库'),
          _buildTabItem(_SettingsTab.about, '关于'),
          const Spacer(),
          _buildSidebarStatusPill(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  String _sidebarIconAsset(_SettingsTab tab, {required bool selected}) {
    switch (tab) {
      case _SettingsTab.general:
        return selected
            ? 'assets/figma/sidebar-general-active-1-20.svg'
            : 'assets/figma/sidebar-general-inactive-1-217.svg';
      case _SettingsTab.api:
        return selected
            ? 'assets/figma/sidebar-api-active-1-224.svg'
            : 'assets/figma/sidebar-api-inactive-1-28.svg';
      case _SettingsTab.models:
        return selected
            ? 'assets/figma/sidebar-models-active-1-398.svg'
            : 'assets/figma/sidebar-models-inactive-1-34.svg';
      case _SettingsTab.permissions:
        return selected
            ? 'assets/figma/sidebar-permissions-active-1-627.svg'
            : 'assets/figma/sidebar-permissions-inactive-1-40.svg';
      case _SettingsTab.runtime:
        return selected
            ? 'assets/figma/sidebar-runtime-active-1-807.svg'
            : 'assets/figma/sidebar-runtime-inactive-1-46.svg';
      case _SettingsTab.about:
        return selected
            ? 'assets/figma/sidebar-about-active-1-963.svg'
            : 'assets/figma/sidebar-about-inactive-1-65.svg';
    }
  }

  Widget _buildTabItem(_SettingsTab tab, String label) {
    final isSelected = _selectedTab == tab;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = tab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0x33155DFC) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SvgPicture.asset(
                _sidebarIconAsset(tab, selected: isSelected),
                width: 30,
                height: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? _textPrimary : _textSecondary,
                  ),
                ),
              ),
              if (isSelected)
                Container(
                  width: 4,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xFF2B7FFF),
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(999),
                      bottomRight: Radius.circular(999),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.only(left: 24, right: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x80E5E5E5), width: 1)),
      ),
      child: Row(
        children: [
          SvgPicture.asset(
            'assets/figma/brand-logo-1-8.svg',
            width: 32,
            height: 32,
          ),
          const SizedBox(width: 12),
          const Text(
            'AI Voice',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: _textMuted,
        ),
      ),
    );
  }

  Widget _buildSidebarStatusPill() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _figmaHairline),
        ),
        child: const Row(
          children: [
            _StatusDot(),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '本地服务运行中',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                      height: 1.2,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Port: 3000',
                    style: TextStyle(
                      fontSize: 11,
                      color: _textMuted,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: const BoxDecoration(
        color: Color(0x80FFFFFF),
        border: Border(bottom: BorderSide(color: Color(0xFFF5F5F5), width: 1)),
      ),
      child: Row(
        children: [
          Text(
            _titleForTab(_selectedTab),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const Spacer(),
          _HeaderIconButton(
            onPressed: widget.controller.showFloatingWindow,
            tooltip: '显示悬浮窗',
            icon: _clippedHeaderActionIcon(isLeft: true),
          ),
          const SizedBox(width: 8),
          _HeaderIconButton(
            onPressed: () => _showMessage('主题切换将在下一步接入'),
            tooltip: '切换主题',
            icon: _clippedHeaderActionIcon(isLeft: false),
          ),
        ],
      ),
    );
  }

  Widget _clippedHeaderActionIcon({required bool isLeft}) {
    // Figma exports the two header icons as one SVG (mic + moon). Clip to match.
    return SizedBox(
      width: 18,
      height: 18,
      child: ClipRect(
        child: Align(
          alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
          widthFactor: 0.5,
          child: SvgPicture.asset(
            'assets/figma/header-actions-1-85.svg',
            width: 76,
            height: 34,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  String _titleForTab(_SettingsTab tab) {
    switch (tab) {
      case _SettingsTab.general:
        return '设置中心';
      case _SettingsTab.api:
        return 'API 配置';
      case _SettingsTab.models:
        return '模型管理';
      case _SettingsTab.permissions:
        return '权限管理';
      case _SettingsTab.runtime:
        return '运行库设置';
      case _SettingsTab.about:
        return '关于';
    }
  }

  Widget _buildBottomBar() {
    return Container(
      height: 69,
      padding: const EdgeInsets.only(right: 16, top: 16),
      decoration: const BoxDecoration(
        color: Color(0x00FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFF5F5F5), width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: _resetEdits,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              foregroundColor: _textSecondary,
              side: BorderSide(color: _figmaHairline.withAlpha(180)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('取消'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: _saveSettings,
            style: FilledButton.styleFrom(
              backgroundColor: _figmaPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('保存更改'),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  void _resetEdits() {
    final settings = widget.controller.settings;
    setState(() {
      _correctionEnabled = settings.correctionEnabled;
      _injectionMode = settings.injectionMode;
      _historyDays = settings.historyDays;
      _provider = settings.apiProvider;

      _baseUrlController.text = settings.apiBaseUrl;
      _modelController.text = settings.apiModel;
      _apiKeyController.text = settings.apiKey;
      _systemPromptController.text = settings.correctionSystemPrompt;
      _nativeLibController.text = settings.nativeLibraryPath ?? '';
      _hotKey = _hotkeyService.parseHotKey(settings.hotkey);
    });
    _showMessage('已撤销未保存修改');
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

  Widget _buildFigmaMainCard({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _figmaHairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: _textMuted,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _buildFigmaLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _textSecondary,
        ),
      ),
    );
  }

  Widget _buildFigmaPill(
    String text, {
    Color background = const Color(0xFFF3F4F6),
    Color foreground = const Color(0xFF6B7280),
    EdgeInsets padding = const EdgeInsets.symmetric(
      horizontal: 10,
      vertical: 6,
    ),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [url]);
        return;
      }
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', url]);
        return;
      }
    } catch (error) {
      _showMessage('打开链接失败：$error');
    }
  }

  Widget _buildGeneralTab() {
    final hotKey = _hotKey;

    Widget hotkeyPill() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: hotKey == null
            ? const Text(
                '未设置',
                style: TextStyle(fontSize: 12, color: _textMuted),
              )
            : HotKeyVirtualView(hotKey: hotKey),
      );
    }

    return SingleChildScrollView(
      child: _buildFigmaMainCard(
        title: '通用设置',
        subtitle: '热键、输入方式与历史记录管理',
        children: [
          _buildFigmaLabel('快捷键'),
          RawKeyboardListener(
            focusNode: _hotkeyFocusNode,
            onKey: _handleHotkeyKey,
            child: GestureDetector(
              onTap: _startHotkeyRecording,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 42,
                      height: 42,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SvgPicture.asset(
                            'assets/figma/general-hotkey-icon-1-107.svg',
                            width: 42,
                            height: 42,
                          ),
                          if (_isRecordingHotkey)
                            Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC2626),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '录音快捷键',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '按下快捷键开始或停止录音',
                            style: TextStyle(fontSize: 12, color: _textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (_isRecordingHotkey) ...[
                      _buildFigmaPill(
                        '录制中... Esc 取消',
                        background: const Color(0xFFFEE2E2),
                        foreground: const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 10),
                    ],
                    hotkeyPill(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _buildFigmaLabel('输入方式'),
          DropdownButtonFormField<InjectionMode>(
            value: _injectionMode,
            decoration: InputDecoration(
              hintText: '无纠错时的文本注入方式',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
            ),
            items: const [
              DropdownMenuItem(value: InjectionMode.type, child: Text('逐字输入')),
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
          const SizedBox(height: 18),
          _buildFigmaLabel('历史记录'),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _historyDays,
                  decoration: InputDecoration(
                    hintText: '识别历史保留天数',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                  ),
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
              const SizedBox(width: 10),
              IconButton(
                tooltip: '清空历史记录',
                onPressed: () async {
                  await widget.controller.clearHistory();
                  if (mounted) _showMessage('已清空历史记录');
                },
                icon: SvgPicture.asset(
                  'assets/figma/general-trash-1-162.svg',
                  width: 18,
                  height: 18,
                ),
                color: const Color(0xFFEF4444),
              ),
            ],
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

    InputDecoration fieldDecoration({String? hint}) {
      return InputDecoration(
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
      );
    }

    return SingleChildScrollView(
      child: _buildFigmaMainCard(
        title: 'API 配置',
        subtitle: '配置 LLM 服务以获得更准确的识别结果',
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Row(
              children: [
                SvgPicture.asset(
                  'assets/figma/api-autocorrect-icon-1-300.svg',
                  width: 42,
                  height: 42,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '自动智能纠错',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '使用 LLM 对语音识别结果进行语义分析与修正',
                        style: TextStyle(fontSize: 12, color: _textMuted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _correctionEnabled,
                  onChanged: (value) =>
                      setState(() => _correctionEnabled = value),
                  activeColor: _figmaPrimary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _buildFigmaLabel('API 供应商'),
          DropdownButtonFormField<String>(
            value: _provider,
            decoration: fieldDecoration(hint: '选择供应商'),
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
              final preset = _providers.firstWhere((item) => item.id == value);
              setState(() {
                _provider = preset.id;
                if (preset.baseUrl.isNotEmpty) {
                  _baseUrlController.text = preset.baseUrl;
                }
              });
            },
          ),
          const SizedBox(height: 8),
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
          const SizedBox(height: 18),
          const Text(
            '接口信息',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 12),
          _buildFigmaLabel('Base URL'),
          TextField(
            controller: _baseUrlController,
            keyboardType: TextInputType.url,
            decoration: fieldDecoration(hint: 'https://api.example.com/v1'),
          ),
          const SizedBox(height: 14),
          _buildFigmaLabel('模型名称'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _modelController,
                  decoration: fieldDecoration(
                    hint: '例如：gpt-4o-mini / qwen-max',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _isTestingApi ? null : _testApiConnection,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFF3F4F6),
                    foregroundColor: const Color(0xFF6B7280),
                    side: const BorderSide(color: Color(0xFFE5E7EB)),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  icon: _isTestingApi
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : SvgPicture.asset(
                          'assets/figma/api-test-icon-1-342.svg',
                          width: 16,
                          height: 16,
                        ),
                  label: const Text('测试连接'),
                ),
              ),
            ],
          ),
          if (_apiTestMessage != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                SvgPicture.asset(
                  _apiTestOk == true
                      ? 'assets/figma/permissions-banner-check-1-691.svg'
                      : 'assets/figma/permissions-warning-1-754.svg',
                  width: 16,
                  height: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _apiTestMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _apiTestOk == true
                          ? const Color(0xFF059669)
                          : const Color(0xFFDC2626),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _buildFigmaLabel('API Key'),
          TextField(
            controller: _apiKeyController,
            obscureText: true,
            decoration: fieldDecoration(hint: '输入密钥'),
          ),
          const SizedBox(height: 16),
          _buildFigmaLabel('纠错提示词 (SYSTEM PROMPT)'),
          TextField(
            controller: _systemPromptController,
            maxLines: 4,
            decoration: fieldDecoration(hint: '留空使用默认纠错提示词'),
          ),
        ],
      ),
    );
  }

  Future<void> _testApiConnection() async {
    if (_isTestingApi) {
      return;
    }
    setState(() {
      _isTestingApi = true;
      _apiTestMessage = null;
      _apiTestOk = null;
    });

    final candidate = widget.controller.settings.copyWith(
      apiBaseUrl: _baseUrlController.text.trim(),
      apiModel: _modelController.text.trim(),
      apiKey: _apiKeyController.text.trim(),
      apiProvider: _provider,
    );

    final sw = Stopwatch()..start();
    try {
      await widget.controller.testApiConnection(candidate);
      sw.stop();
      if (!mounted) return;
      setState(() {
        _apiTestOk = true;
        _apiTestMessage = '连接成功（${sw.elapsedMilliseconds}ms）';
      });
    } catch (error) {
      sw.stop();
      if (!mounted) return;
      setState(() {
        _apiTestOk = false;
        _apiTestMessage = '连接失败：$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isTestingApi = false;
        });
      }
    }
  }

  Widget _buildModelsTab() {
    final installedModels = widget.controller.installedModels;
    final installedById = <String, InstalledModel>{
      for (final model in installedModels) model.id: model,
    };
    final activeId = widget.controller.activeModel?.id;
    final catalog = widget.controller.modelCatalog;
    final catalogIds = catalog.map((e) => e.id).toSet();
    final extraInstalled = installedModels
        .where((m) => !catalogIds.contains(m.id))
        .map(
          (m) => ModelEntry(
            id: m.id,
            name: m.name,
            tier: '本地',
            description: '本地导入模型',
            url: '',
            modelType: m.modelType,
          ),
        )
        .toList();
    final listEntries = [...catalog, ...extraInstalled];

    Future<void> confirmUninstall(InstalledModel model) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('删除模型？'),
            content: Text('将删除本地模型目录：\n${model.name}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('删除'),
              ),
            ],
          );
        },
      );
      if (ok != true) return;
      try {
        await widget.controller.uninstallModel(model);
        if (mounted) {
          _showMessage('已删除：${model.name}');
        }
      } catch (error) {
        if (mounted) {
          _showMessage('删除失败：$error');
        }
      }
    }

    Widget heroCard() {
      final activeModel = widget.controller.activeModel;
      final title = activeModel?.name ?? '尚未选择模型';
      final subtitle = activeModel == null
          ? '请从下方列表选择或下载模型'
          : 'Powered by Sherpa-ONNX';
      return Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 18, 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1D4ED8), Color(0xFF4F46E5)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D4ED8).withAlpha(35),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(36),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withAlpha(54),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SvgPicture.asset(
                          'assets/figma/models-current-check-1-471.svg',
                          width: 14,
                          height: 14,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '当前使用',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withAlpha(200),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: widget.controller.openModelManager,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1D4ED8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: const Text('配置参数'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: widget.controller.openModelManager,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withAlpha(70)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: const Text('查看详情'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SvgPicture.asset(
              'assets/figma/models-hero-disk-1-483.svg',
              width: 56,
              height: 56,
            ),
          ],
        ),
      );
    }

    Widget modelItem(ModelEntry entry) {
      final installed = installedById[entry.id];
      final isActive = activeId != null && entry.id == activeId;
      final isDownloading = widget.controller.downloadingModelId == entry.id;
      final progress = widget.controller.downloadProgress;

      final borderColor = isActive
          ? const Color(0xFF2B7FFF)
          : const Color(0xFFE5E7EB);
      final bg = isActive ? const Color(0xFFF2F7FF) : Colors.white;

      Widget trailing() {
        if (installed != null) {
          if (isActive) {
            return _buildFigmaPill(
              '已启用',
              background: const Color(0xFFEFF6FF),
              foreground: const Color(0xFF2563EB),
            );
          }
          return TextButton(
            onPressed: () async {
              await widget.controller.selectModel(installed);
              if (mounted) _showMessage('已切换模型');
            },
            child: const Text('启用'),
          );
        }
        if (isDownloading) {
          final pct = ((progress ?? 0) * 100).clamp(0, 100).toStringAsFixed(0);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(
                '$pct%',
                style: const TextStyle(fontSize: 12, color: _textMuted),
              ),
            ],
          );
        }
        return TextButton(
          onPressed: () async {
            final ok = await widget.controller.downloadModel(entry);
            if (!mounted) return;
            if (!ok) {
              _showMessage(widget.controller.downloadError ?? '模型下载失败');
            }
          },
          child: const Text('下载'),
        );
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            SvgPicture.asset(
              'assets/figma/models-row-icon-1-498.svg',
              width: 42,
              height: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      if (installed != null)
                        _buildFigmaPill(
                          '已安装',
                          background: const Color(0xFFEAFBF0),
                          foreground: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _textMuted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.tier,
                    style: const TextStyle(fontSize: 11, color: _textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing(),
            if (installed != null) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: '删除',
                onPressed: () => confirmUninstall(installed),
                icon: SvgPicture.asset(
                  'assets/figma/models-row-trash-1-516.svg',
                  width: 18,
                  height: 18,
                ),
                color: const Color(0xFF9CA3AF),
              ),
            ],
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: _buildFigmaMainCard(
        title: '模型管理',
        subtitle: '管理本地离线语音识别模型（Powered by Sherpa-ONNX）',
        children: [
          heroCard(),
          const SizedBox(height: 18),
          Row(
            children: [
              const Text(
                '可用模型列表',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _textMuted,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed('models', arguments: 2),
                child: const Text('导入本地模型'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...listEntries.map(modelItem),
        ],
      ),
    );
  }

  Widget _buildPermissionsTab() {
    final ready = _accessibilityChecked && _accessibilityGranted;
    final bannerBg = ready ? const Color(0xFFEAFBF0) : const Color(0xFFFFF7ED);
    final bannerFg = ready ? const Color(0xFF059669) : const Color(0xFFB45309);
    final bannerTitle = ready ? '系统权限完整可用' : '系统权限未完整配置';
    final bannerSub = ready
        ? '所有核心功能（录音、文本注入、快捷键）均已获授权。'
        : '请按下方提示在系统设置中开启必要权限。';

    Widget permissionRow({
      required String iconAsset,
      required String title,
      required String subtitle,
      required bool granted,
      required String actionLabel,
      required VoidCallback onAction,
    }) {
      final pill = _buildFigmaPill(
        granted ? '已开启' : '未授权',
        background: granted ? const Color(0xFFEAFBF0) : const Color(0xFFFEE2E2),
        foreground: granted ? const Color(0xFF059669) : const Color(0xFFDC2626),
      );
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFBFBFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF0F0F2)),
        ),
        child: Row(
          children: [
            SvgPicture.asset(iconAsset, width: 42, height: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: _textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (granted)
              pill
            else
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _figmaPrimary,
                  side: const BorderSide(color: Color(0xFFBBD4FF)),
                  backgroundColor: const Color(0xFFEFF6FF),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                child: Text(actionLabel),
              ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: _buildFigmaMainCard(
        title: '权限管理',
        subtitle: '确保应用程序拥有正常工作所需的系统权限',
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: bannerBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: bannerBg.withAlpha(0)),
            ),
            child: Row(
              children: [
                SvgPicture.asset(
                  ready
                      ? 'assets/figma/permissions-banner-check-1-691.svg'
                      : 'assets/figma/permissions-warning-1-754.svg',
                  width: 18,
                  height: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bannerTitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: bannerFg,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bannerSub,
                        style: TextStyle(fontSize: 12, color: bannerFg),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          permissionRow(
            iconAsset: 'assets/figma/permissions-accessibility-1-702.svg',
            title: '辅助功能 (Accessibility)',
            subtitle: '用于模拟键盘输入与发送全局快捷键事件。',
            granted: _accessibilityChecked && _accessibilityGranted,
            actionLabel: '授权',
            onAction: () async {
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
          ),
          const SizedBox(height: 12),
          permissionRow(
            iconAsset: 'assets/figma/permissions-mic-1-717.svg',
            title: '麦克风访问',
            subtitle: '用于录制语音并进行离线识别。',
            granted: true,
            actionLabel: '授权',
            onAction: () => _openSystemSettings(_PermissionType.microphone),
          ),
          const SizedBox(height: 12),
          permissionRow(
            iconAsset: 'assets/figma/permissions-keyboard-1-733.svg',
            title: '输入监控',
            subtitle: '用于检测当前输入光标位置上下文（高级纠错需开启）。',
            granted: false,
            actionLabel: '授权',
            onAction: () =>
                _openSystemSettings(_PermissionType.inputMonitoring),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: SvgPicture.asset(
                        'assets/figma/permissions-warning-1-754.svg',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'macOS 系统更新后可能需要重新授予辅助功能权限。',
                    style: TextStyle(fontSize: 12, color: _textMuted),
                  ),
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
    final resolvedPath = widget.controller.resolvedRuntimePath;
    final runtimePath =
        widget.controller.settings.nativeLibraryPath ?? _runtimeDir ?? '-';
    final runtimeProgress = widget.controller.runtimeDownloadProgress;
    final runtimeError = widget.controller.runtimeDownloadError;
    final isDownloading = widget.controller.isRuntimeDownloading;

    Widget terminal() {
      final green = runtimeReady
          ? const Color(0xFF22C55E)
          : const Color(0xFFF87171);
      final lines = <String>[
        r'$ check-runtime-status',
        runtimeReady
            ? '✓ sherpa-onnx core library found'
            : '✗ sherpa-onnx core library not found',
        runtimeReady
            ? '✓ vad model loaded (silero_vad.onnx)'
            : '• vad model loaded (pending)',
        runtimeReady
            ? '✓ punc model loaded (ct-transformer)'
            : '• punc model loaded (pending)',
        runtimeReady
            ? 'Runtime ready. Engine v1.12.23-osx-universal2'
            : 'Runtime not ready. Configure runtime path or download runtime.',
      ];
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: const Color(0xFF111111),
          borderRadius: BorderRadius.circular(14),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontSize: 12,
            height: 1.5,
            color: Color(0xFFE5E7EB),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < lines.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    lines[i],
                    style: TextStyle(
                      color: i == 0
                          ? const Color(0xFF9CA3AF)
                          : (lines[i].startsWith('✓') ||
                                lines[i].startsWith('✗'))
                          ? green
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      child: _buildFigmaMainCard(
        title: '运行库设置',
        subtitle: '管理离线语音识别引擎所需的依赖文件',
        children: [
          terminal(),
          const SizedBox(height: 16),
          _buildFigmaLabel('sherpa-onnx 库路径'),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    resolvedPath ?? runtimePath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _textPrimary),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: '打开目录',
                  onPressed: _openRuntimeFolder,
                  icon: SvgPicture.asset(
                    'assets/figma/runtime-folder-1-885.svg',
                    width: 18,
                    height: 18,
                  ),
                  color: _figmaPrimary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await widget.controller.reloadRuntime();
                  if (mounted) {
                    _showMessage('已重新检测运行库');
                  }
                },
                icon: SvgPicture.asset(
                  'assets/figma/runtime-refresh-1-890.svg',
                  width: 16,
                  height: 16,
                ),
                label: const Text('重新加载运行库'),
              ),
              const SizedBox(width: 12),
              if (!runtimeReady)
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
                      : SvgPicture.asset(
                          'assets/figma/models-download-icon-1-580.svg',
                          width: 16,
                          height: 16,
                        ),
                  label: Text(isDownloading ? '下载中...' : '下载运行库'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _figmaPrimary,
                    foregroundColor: Colors.white,
                  ),
                ),
            ],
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
    Widget techCard({
      required Color accent,
      required String title,
      required String subtitle,
    }) {
      return Container(
        width: 260,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFBFBFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF0F0F2)),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 34,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: _textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget logCard() {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _figmaHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '运行日志',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              '用于排查识别/纠错/注入问题',
              style: TextStyle(fontSize: 12, color: _textMuted),
            ),
            const SizedBox(height: 12),
            FutureBuilder<String?>(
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
                          icon: SvgPicture.asset(
                            'assets/figma/runtime-folder-1-885.svg',
                            width: 16,
                            height: 16,
                          ),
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
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFigmaMainCard(
            title: '关于',
            subtitle: 'AI Voice Input',
            children: [
              const SizedBox(height: 6),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: Colors.white.withAlpha(0),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2B7FFF).withAlpha(28),
                            blurRadius: 18,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SvgPicture.asset(
                          'assets/figma/about-app-icon-1-1002.svg',
                          width: 64,
                          height: 64,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '爱依 AI Voice',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'v1.2.0 (Build 20240310)',
                      style: TextStyle(fontSize: 12, color: _textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                '技术栈',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  techCard(
                    accent: const Color(0xFF06B6D4),
                    title: 'Flutter',
                    subtitle: '跨平台 UI 框架',
                  ),
                  techCard(
                    accent: const Color(0xFF8B5CF6),
                    title: 'Sherpa-ONNX',
                    subtitle: '离线语音识别引擎',
                  ),
                  techCard(
                    accent: const Color(0xFFF97316),
                    title: 'Native',
                    subtitle: '系统级文本注入',
                  ),
                  techCard(
                    accent: const Color(0xFF3B82F6),
                    title: 'LLM API',
                    subtitle: '语义纠错能力',
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                '链接',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        _openUrl('https://github.com/fantasysea/aiinputer'),
                    icon: SvgPicture.asset(
                      'assets/figma/about-link-github-1-1049.svg',
                      width: 16,
                      height: 16,
                    ),
                    label: const Text('GitHub'),
                  ),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    onPressed: () => _openUrl('https://example.com'),
                    icon: SvgPicture.asset(
                      'assets/figma/about-link-web-1-1054.svg',
                      width: 16,
                      height: 16,
                    ),
                    label: const Text('官网'),
                  ),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    onPressed: () => _openUrl('https://example.com/privacy'),
                    icon: SvgPicture.asset(
                      'assets/figma/about-link-privacy-1-1060.svg',
                      width: 16,
                      height: 16,
                    ),
                    label: const Text('隐私协议'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          logCard(),
        ],
      ),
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
      correctionSystemPrompt: _systemPromptController.text.trim(),
      hotkey: formatted,
      historyDays: _historyDays,
      nativeLibraryPath: _nativeLibController.text.trim().isEmpty
          ? null
          : _nativeLibController.text.trim(),
    );
    await widget.controller.updateSettings(updated);
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.onPressed,
    required this.tooltip,
    required this.icon,
  });

  final Widget icon;
  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(200),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _figmaHairline.withAlpha(120), width: 1),
          ),
          child: Center(child: icon),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
