import 'package:flutter/material.dart';

import '../app/app_controller.dart';
import '../app/app_state.dart';
import 'pages/history_page.dart';
import 'pages/model_manager_page.dart';
import 'pages/settings_page.dart';
import 'ui_tokens.dart';

const _shellBackground = uiShellBackground;
const _sidebarBackground = uiSidebarBackground;
const _surfaceBackground = uiSurfaceBackground;
const _primaryColor = uiPrimaryColor;
const _textPrimary = uiTextPrimary;
const _textSecondary = uiTextSecondary;
const _textMuted = uiTextMuted;

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, this.initialIndex = 0});

  final AppController controller;
  final int initialIndex;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _selectedIndex;

  final List<_NavItem> _navItems = [
    _NavItem(icon: Icons.home_rounded, label: '首页', index: 0),
    _NavItem(icon: Icons.history_rounded, label: '记忆', index: 1),
    _NavItem(icon: Icons.bolt_rounded, label: '技能', index: 2),
    _NavItem(icon: Icons.settings_rounded, label: '设置', index: 3),
  ];

  @override
  void initState() {
    super.initState();
    final clamped = widget.initialIndex.clamp(0, _navItems.length - 1);
    _selectedIndex = clamped;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _shellBackground,
      body: SafeArea(
        child: Row(
          children: [
            _buildSidebar(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                child: _buildContentSurface(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 236,
      decoration: BoxDecoration(
        color: _sidebarBackground,
        border: Border(
          right: BorderSide(color: Colors.black.withAlpha(10), width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2F6BFF), Color(0xFF6B8BFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withAlpha(35),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.mic_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '爱依',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'AI 语音输入',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFE8EDFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: Text(
              '导航',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _textMuted,
                letterSpacing: 0.8,
              ),
            ),
          ),
          ..._navItems.map((item) => _buildNavItem(item)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatusIndicator(),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => widget.controller.startRecording(),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('开始录音'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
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

  Widget _buildNavItem(_NavItem item) {
    final isSelected = _selectedIndex == item.index;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _selectedIndex = item.index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? _primaryColor.withAlpha(40)
                  : Colors.transparent,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: _primaryColor.withAlpha(18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [],
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isSelected
                      ? _primaryColor.withAlpha(15)
                      : const Color(0xFFF0F2F7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  item.icon,
                  size: 18,
                  color: isSelected ? _primaryColor : _textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                item.label,
                style: TextStyle(
                  fontSize: 14,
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

  Widget _buildStatusIndicator() {
    final isRecording = widget.controller.status == AppStatus.recording;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isRecording ? const Color(0xFFFFE8E8) : const Color(0xFFE9F7F1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isRecording
              ? const Color(0xFFFECACA)
              : const Color(0xFFD1FAE5),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: isRecording
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF10B981),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isRecording ? '录音中，松开快捷键结束' : '随时就绪，可直接说话',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isRecording
                    ? const Color(0xFFB91C1C)
                    : const Color(0xFF047857),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_selectedIndex) {
      case 0:
        return _HomePage(controller: widget.controller);
      case 1:
        return HistoryPage(controller: widget.controller);
      case 2:
        return ModelManagerPage(controller: widget.controller);
      case 3:
        return SettingsPage(controller: widget.controller);
      default:
        return _HomePage(controller: widget.controller);
    }
  }

  Widget _buildContentSurface() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: Container(
        key: ValueKey(_selectedIndex),
        decoration: BoxDecoration(
          color: _surfaceBackground,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE6E9F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: _buildContent(),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final int index;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.index,
  });
}

/// Home page with quick recording button and recent history
class _HomePage extends StatelessWidget {
  final AppController controller;

  const _HomePage({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final history = controller.history;
        final totalCount = history.length;
        final todayCount = history.where((entry) {
          final now = DateTime.now();
          return entry.createdAt.year == now.year &&
              entry.createdAt.month == now.month &&
              entry.createdAt.day == now.day;
        }).length;
        final status = controller.status;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 900;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '首页',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () => controller.startRecording(),
                        icon: const Icon(Icons.mic_rounded, size: 18),
                        label: const Text('开始录音'),
                        style: FilledButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildStatCard(
                        label: '今日识别',
                        value: '$todayCount 条',
                        icon: Icons.today,
                        color: const Color(0xFF10B981),
                      ),
                      _buildStatCard(
                        label: '累计记录',
                        value: '$totalCount 条',
                        icon: Icons.auto_awesome,
                        color: _primaryColor,
                      ),
                      _buildStatCard(
                        label: '当前快捷键',
                        value: controller.settings.hotkey,
                        icon: Icons.keyboard,
                        color: const Color(0xFF8B5CF6),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                children: [
                                  _buildHeroCard(status),
                                  const SizedBox(height: 16),
                                  _buildQuickActions(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(child: _buildRecentHistory()),
                          ],
                        )
                      : Column(
                          children: [
                            _buildHeroCard(status),
                            const SizedBox(height: 16),
                            _buildQuickActions(),
                            const SizedBox(height: 16),
                            _buildRecentHistory(),
                          ],
                        ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6E9F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withAlpha(18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: _textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(AppStatus status) {
    final isRecording = status == AppStatus.recording;
    final statusText = _statusText(status);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF2F6BFF), const Color(0xFF6B8BFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              if (isRecording) {
                controller.stopRecording();
              } else {
                controller.startRecording();
              }
            },
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(35),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withAlpha(50)),
              ),
              child: Icon(
                isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                size: 42,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isRecording ? '松开快捷键结束录音' : '点击开始，或使用快捷键快速录音',
                  style: TextStyle(
                    color: Colors.white.withAlpha(190),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '快捷键: ${controller.settings.hotkey}',
                    style: TextStyle(
                      color: Colors.white.withAlpha(220),
                      fontSize: 12,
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

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6E9F0)),
      ),
      child: Row(
        children: [
          _buildActionButton(
            icon: Icons.settings,
            label: '设置',
            onTap: controller.openSettings,
          ),
          const SizedBox(width: 12),
          _buildActionButton(
            icon: Icons.history,
            label: '历史',
            onTap: controller.openHistory,
          ),
          const SizedBox(width: 12),
          _buildActionButton(
            icon: Icons.bolt,
            label: '模型',
            onTap: controller.openModelManager,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: _primaryColor),
        label: Text(
          label,
          style: const TextStyle(fontSize: 13, color: _textPrimary),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: const BorderSide(color: Color(0xFFE6E9F0)),
        ),
      ),
    );
  }

  Widget _buildRecentHistory() {
    final recent = controller.history.take(6).toList();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6E9F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '最近记录',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (recent.isEmpty)
            const Text(
              '暂无记录',
              style: TextStyle(fontSize: 13, color: _textMuted),
            )
          else
            ...recent.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatTime(entry.createdAt),
                      style: const TextStyle(fontSize: 11, color: _textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: _textPrimary),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  String _statusText(AppStatus status) {
    switch (status) {
      case AppStatus.idle:
        return '准备就绪';
      case AppStatus.recording:
        return '正在录音';
      case AppStatus.recognizing:
        return '识别中';
      case AppStatus.correcting:
        return '纠错中';
      case AppStatus.done:
        return '已完成';
      case AppStatus.error:
        return '发生错误';
    }
  }
}
