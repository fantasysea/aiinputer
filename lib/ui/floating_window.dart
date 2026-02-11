import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:window_manager/window_manager.dart';

import '../app/app_controller.dart';
import '../app/app_state.dart';
import 'ui_tokens.dart';
import 'waveform_painter.dart';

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
        final hotkeyLabel = controller.settings.hotkey;

        String title;
        String? subtitle;
        if (status == AppStatus.idle && !hasPreview) {
          title = '点击说话...';
          subtitle = '或者按下 $hotkeyLabel 开始';
        } else if (status == AppStatus.recording) {
          title = '正在录音';
          subtitle = '再次点击结束';
        } else if (status == AppStatus.error) {
          title = '发生错误';
          subtitle = errorMessage;
        } else if (status != AppStatus.recording && hasPreview) {
          title = _latestSnippet(preview);
          subtitle = _statusText(status);
        } else {
          title = _statusText(status);
          subtitle = null;
        }

        Future<void> toggleRecording() async {
          if (status == AppStatus.idle || status == AppStatus.done) {
            await controller.startRecording();
            return;
          }
          if (status == AppStatus.recording) {
            await controller.stopRecording();
          }
        }

        return Material(
          color: Colors.transparent,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => windowManager.startDragging(),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                width: 320,
                height: 66,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(26),
                      blurRadius: 24,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 10),
                    _MicButton(
                      status: status,
                      onTap: () {
                        if (status == AppStatus.error) {
                          controller.openSettings();
                          return;
                        }
                        toggleRecording();
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: uiTextPrimary,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (status == AppStatus.recording)
                            SizedBox(
                              height: 16,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: WaveformPainter(
                                  values: waveform,
                                  color: uiPrimaryColor.withAlpha(190),
                                ),
                              ),
                            )
                          else
                            Text(
                              subtitle ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: status == AppStatus.error
                                    ? const Color(0xFFDC2626)
                                    : uiTextMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _FloatingActions(
                      status: status,
                      onSettings: controller.openSettings,
                      onClose: () async {
                        await windowManager.hide();
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

String _statusText(AppStatus status) {
  switch (status) {
    case AppStatus.idle:
      return '待命';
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
  final tail = trimmed.substring(trimmed.length - maxChars);
  return '…$tail';
}

class _MicButton extends StatefulWidget {
  const _MicButton({required this.status, required this.onTap});

  final AppStatus status;
  final VoidCallback onTap;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
      lowerBound: 0.9,
      upperBound: 1.0,
    );
    _updatePulse();
  }

  @override
  void didUpdateWidget(covariant _MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _updatePulse();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _updatePulse() {
    if (widget.status == AppStatus.recording) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRecording = widget.status == AppStatus.recording;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final scale = isRecording ? _pulse.value : 1.0;
        return Transform.scale(
          scale: scale,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 44,
              height: 44,
              decoration: isRecording
                  ? BoxDecoration(
                      color: const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFEF4444).withAlpha(70),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    )
                  : null,
              child: Center(
                child: isRecording
                    ? SvgPicture.asset(
                        'assets/figma/floating-mic-white-1-1275.svg',
                        width: 20,
                        height: 20,
                      )
                    : SvgPicture.asset(
                        'assets/figma/floating-mic-idle-1-1476.svg',
                        width: 40,
                        height: 40,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FloatingActions extends StatefulWidget {
  const _FloatingActions({
    required this.status,
    required this.onSettings,
    required this.onClose,
  });

  final AppStatus status;
  final VoidCallback onSettings;
  final VoidCallback onClose;

  @override
  State<_FloatingActions> createState() => _FloatingActionsState();
}

class _FloatingActionsState extends State<_FloatingActions> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isRecording = widget.status == AppStatus.recording;
    final asset = isRecording
        ? 'assets/figma/floating-actions-recording-1-1265.svg'
        : 'assets/figma/floating-actions-1-1467.svg';

    return Tooltip(
      message: '设置 / 关闭',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Container(
          height: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: _hovered ? const Color(0xFFF3F4F6) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: SizedBox(
              width: 73,
              height: 28,
              child: Stack(
                children: [
                  SvgPicture.asset(asset, width: 73, height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: widget.onSettings,
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: widget.onClose,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
