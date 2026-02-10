import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../services/models.dart';
import '../ui_tokens.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final history = controller.history;
        final todayCount = _countToday(history);
        return Scaffold(
          backgroundColor: uiSurfaceBackground,
          body: Column(
            children: [
              _buildHeader(context, history.length, todayCount),
              Expanded(
                child: history.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                        itemCount: history.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final entry = history[index];
                          return _HistoryCard(entry: entry);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, int total, int todayCount) {
    final routeName = ModalRoute.of(context)?.settings.name;
    final isStandaloneRoute = routeName == 'history';
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
      decoration: BoxDecoration(
        color: uiSurfaceBackground,
        border: Border(bottom: BorderSide(color: uiCardBorder, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '历史记录',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: uiTextPrimary,
                ),
              ),
              const Spacer(),
              if (isStandaloneRoute)
                TextButton.icon(
                  onPressed: () => controller.openSettings(),
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: const Text('设置'),
                ),
              if (isStandaloneRoute) const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () async => controller.clearHistory(),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('清空'),
              ),
              const SizedBox(width: 8),
              if (isStandaloneRoute)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('关闭'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    side: const BorderSide(color: uiCardBorder),
                    foregroundColor: uiTextSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '保留 ${controller.settings.historyDays} 天语音识别历史',
            style: const TextStyle(fontSize: 13, color: uiTextMuted),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildStatPill(
                label: '今日新增',
                value: '$todayCount 条',
                icon: Icons.today,
                color: const Color(0xFF10B981),
              ),
              _buildStatPill(
                label: '累计记录',
                value: '$total 条',
                icon: Icons.auto_awesome,
                color: uiPrimaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: uiCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withAlpha(18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: uiTextMuted),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: uiTextPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: uiCardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(6),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 48, color: Color(0xFFC4C7D0)),
            const SizedBox(height: 12),
            const Text(
              '暂无记录',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: uiTextSecondary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              '开始录音后，这里会显示识别结果',
              style: TextStyle(fontSize: 12, color: uiTextMuted),
            ),
          ],
        ),
      ),
    );
  }

  int _countToday(List<HistoryEntry> history) {
    final now = DateTime.now();
    return history.where((entry) {
      final createdAt = entry.createdAt;
      return createdAt.year == now.year &&
          createdAt.month == now.month &&
          createdAt.day == now.day;
    }).length;
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: uiCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _formatTime(entry.createdAt),
                style: const TextStyle(fontSize: 12, color: uiTextMuted),
              ),
              const SizedBox(width: 8),
              if (entry.corrected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F0FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '已纠错',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: uiPrimaryColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            entry.text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: uiTextPrimary,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${twoDigits(time.month)}-${twoDigits(time.day)} '
        '${twoDigits(time.hour)}:${twoDigits(time.minute)}';
  }
}
