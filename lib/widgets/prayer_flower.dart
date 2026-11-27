import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/prayer_log.dart';

/// وردة الصلوات الخمس
/// - مسجد: ورقة كبيرة (scale = 1.0)
/// - جماعة: وسط (0.78)
/// - منفرد: صغيرة (0.56)
/// - لم تُسجَّل: رمادية (0.72)
class PrayerFlowerWidget extends StatelessWidget {
  const PrayerFlowerWidget({
    super.key,
    required this.statuses,
    this.size = 130,
  });

  final Map<PrayerName, PrayerStatus> statuses;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size * 1.15),
      painter: _FlowerPainter(statuses),
    );
  }
}

class _FlowerPainter extends CustomPainter {
  _FlowerPainter(this.statuses);
  final Map<PrayerName, PrayerStatus> statuses;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final flowerY = size.height * 0.36;

    // ── الساق ──
    final stemPaint = Paint()
      ..color = const Color(0xFF3E8E5A)
      ..strokeWidth = size.width * 0.055
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(cx, flowerY + 8),
      Offset(cx, size.height * 0.96),
      stemPaint,
    );

    // ── الأوراق ──
    final leafPaint = Paint()..color = const Color(0xFF4CA368);

    canvas.save();
    canvas.translate(cx - 2, size.height * 0.74);
    canvas.rotate(-0.65);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-size.width * 0.14, 0),
        width: size.width * 0.28,
        height: size.width * 0.13,
      ),
      leafPaint,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(cx + 2, size.height * 0.67);
    canvas.rotate(0.55);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.12, 0),
        width: size.width * 0.24,
        height: size.width * 0.11,
      ),
      leafPaint,
    );
    canvas.restore();

    // ── البتلات ──
    final order = [
      PrayerName.fajr,
      PrayerName.dhuhr,
      PrayerName.asr,
      PrayerName.maghrib,
      PrayerName.isha,
    ];
    final maxLen = size.width * 0.33;
    final maxWid = size.width * 0.21;

    for (int i = 0; i < 5; i++) {
      final p = order[i];
      final status = statuses[p] ?? PrayerStatus.pending;
      final angle = -math.pi / 2 + (i * 2 * math.pi / 5);

      final (scale, color) = switch (status) {
        PrayerStatus.mosque => (1.0, p.flowerColor),
        PrayerStatus.congregation => (0.78, p.flowerColor),
        PrayerStatus.individual =>
          (0.56, p.flowerColor.withValues(alpha: 0.85)),
        _ => (0.72, const Color(0xFFE5E8E5)),
      };

      canvas.save();
      canvas.translate(cx, flowerY);
      canvas.rotate(angle);
      final petalRect = Rect.fromCenter(
        center: Offset(maxLen * scale * 0.56, 0),
        width: maxLen * scale,
        height: maxWid * scale,
      );
      canvas.drawOval(petalRect, Paint()..color = color);
      canvas.restore();
    }

    // ── قلب الوردة ──
    canvas.drawCircle(
      Offset(cx, flowerY),
      size.width * 0.085,
      Paint()..color = const Color(0xFFFDFBF4),
    );
    canvas.drawCircle(
      Offset(cx, flowerY),
      size.width * 0.085,
      Paint()
        ..color = const Color(0xFFD5DCD6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _FlowerPainter old) =>
      old.statuses != statuses;
}