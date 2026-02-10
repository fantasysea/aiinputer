import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../app/app_controller.dart';
import '../app/app_state.dart';
import 'ui_tokens.dart';
import 'waveform_painter.dart';

const _floatingBackgroundTop = Color(0xFFFDFEFF);
const _floatingBackgroundBottom = Color(0xFFF2F6FF);

class FloatingWindow extends StatelessWidget {
  const FloatingWindow({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final status = controller.status;
        final waveform = controller.waveform;
        final errorMessage = controller.errorMessage;
        final preview = controller.previewText?.trim();
        final hasPreview = preview != null && preview.isNotEmpty;
        final statusLabel = _statusText(status);
        final primaryLabel = status == AppStatus.error
            ? statusLabel
            : (status != AppStatus.recording &&
                  preview != null &&
                  preview.isNotEmpty)
            ? _latestSnippet(preview)
            : statusLabel;
        return Material(
          color: Colors.transparent,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => windowManager.startDragging(),
            onTap: () {
              if (status == AppStatus.idle || status == AppStatus.done) {
                controller.startRecording();
                return;
              }
              if (status == AppStatus.recording) {
                controller.stopRecording();
                return;
              }
              if (status == AppStatus.error) {
                controller.openSettings();
              }
            },
            child: Center(
              child: Container(
                width: 240,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_floatingBackgroundTop, _floatingBackgroundBottom],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 14),
                        StatusIndicator(status: status),
                        const Spacer(),
                        _SettingsButton(onTap: controller.openSettings),
                        const SizedBox(width: 12),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 72),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            primaryLabel,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: uiTextPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.02,
                              height: 1.0,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          if (status == AppStatus.error)
                            Text(
                              errorMessage ?? '未知错误',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: -0.02,
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          else if (status == AppStatus.recording)
                            SizedBox(
                              height: 16,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: WaveformPainter(
                                  values: waveform,
                                  color: uiPrimaryColor.withAlpha(170),
                                ),
                              ),
                            )
                          else if (status == AppStatus.idle && !hasPreview)
                            SizedBox(
                              height: 16,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: WaveformPainter(
                                  values: waveform,
                                  color: uiPrimaryColor.withAlpha(120),
                                ),
                              ),
                            )
                          else if (hasPreview)
                            Text(
                              statusLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: uiTextMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.02,
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          else
                            const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _statusText(AppStatus status) {
    switch (status) {
      case AppStatus.idle:
        return '点击说话';
      case AppStatus.recording:
        return '录音中';
      case AppStatus.recognizing:
        return '识别中';
      case AppStatus.correcting:
        return '纠错中';
      case AppStatus.done:
        return '完成';
      case AppStatus.error:
        return '错误';
    }
  }

  String _latestSnippet(String text) {
    const maxChars = 26;
    final trimmed = text.trim();
    if (trimmed.length <= maxChars) {
      return trimmed;
    }
    // Show the newest tail portion for long recognition results.
    final tail = trimmed.substring(trimmed.length - maxChars);
    return '…$tail';
  }
}

class StatusIndicator extends StatefulWidget {
  const StatusIndicator({super.key, required this.status});

  final AppStatus status;

  @override
  State<StatusIndicator> createState() => _StatusIndicatorState();
}

class _StatusIndicatorState extends State<StatusIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
      lowerBound: 0.65,
      upperBound: 1,
    );
    _updateAnimation();
  }

  @override
  void didUpdateWidget(covariant StatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _updateAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateAnimation() {
    if (widget.status == AppStatus.recording) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(widget.status);
    final fill = _statusFill(widget.status);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final scale = widget.status == AppStatus.recording
            ? _controller.value
            : 1.0;
        return Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          child: Transform.scale(
            scale: scale,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: color.withAlpha(140), width: 0.8),
                boxShadow: [
                  BoxShadow(
                    color: color.withAlpha(60),
                    blurRadius: 8,
                    spreadRadius: 0.5,
                  ),
                ],
              ),
              child: Icon(Icons.mic_rounded, size: 16, color: color),
            ),
          ),
        );
      },
    );
  }

  Color _statusColor(AppStatus status) {
    switch (status) {
      case AppStatus.idle:
        return const Color(0xFF9CA3AF);
      case AppStatus.recording:
        return const Color(0xFFEF4444);
      case AppStatus.recognizing:
        return const Color(0xFF3B82F6);
      case AppStatus.correcting:
        return const Color(0xFFF59E0B);
      case AppStatus.done:
        return const Color(0xFF10B981);
      case AppStatus.error:
        return const Color(0xFFDC2626);
    }
  }

  Color _statusFill(AppStatus status) {
    switch (status) {
      case AppStatus.idle:
        return const Color(0xFFF1F3F5);
      case AppStatus.recording:
        return const Color(0xFFFFE8E8);
      case AppStatus.recognizing:
        return const Color(0xFFE0EEFF);
      case AppStatus.correcting:
        return const Color(0xFFFFF1DA);
      case AppStatus.done:
        return const Color(0xFFE6F7EE);
      case AppStatus.error:
        return const Color(0xFFFFE5E5);
    }
  }
}

class _SettingsButton extends StatefulWidget {
  const _SettingsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<_SettingsButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: _getButtonColor(),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.settings_rounded,
            size: 14,
            color: uiTextSecondary,
          ),
        ),
      ),
    );
  }

  Color _getButtonColor() {
    if (_isPressed) {
      return const Color(0xFFE6E9F5);
    }
    if (_isHovered) {
      return const Color(0xFFF2F4FB);
    }
    return Colors.transparent;
  }
}
