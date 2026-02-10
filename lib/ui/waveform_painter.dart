import 'package:flutter/material.dart';

class WaveformPainter extends CustomPainter {
  WaveformPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final barCount = values.isEmpty ? 1 : values.length;
    final barWidth = size.width / barCount;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (var i = 0; i < barCount; i++) {
      final value = values[i].clamp(0.05, 1.0);
      final barHeight = size.height * value;
      final left = i * barWidth + barWidth * 0.2;
      final top = size.height - barHeight;
      final rect = Rect.fromLTWH(left, top, barWidth * 0.6, barHeight);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(2));
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.color != color;
  }
}
