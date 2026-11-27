import 'dart:math' as math;
import 'package:flutter/material.dart';

/// نجمة إسلامية ثمانية الأضلاع (ربع الحزب ۞) كوسام مع عمق معدني حقيقي.
///
/// - [tierColors]: قائمة 3 ألوان للتدرج المعدني (فاتح → متوسط → غامق).
/// - [progress]: 0.0 لـ 1.0 — رسم قوس تقدم حول الوسام المقفول.
class IslamicMedalWidget extends StatelessWidget {
  const IslamicMedalWidget({
    super.key,
    required this.icon,
    required this.tierColors,
    required this.unlocked,
    this.progress = 0.0,
    this.size = 78,
  });

  final IconData icon;
  final List<Color> tierColors;
  final bool unlocked;
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RubElHizbMedalPainter(
              colors: unlocked
                  ? tierColors
                  : const [
                      Color(0xFF2B302E),
                      Color(0xFF1D2220),
                      Color(0xFF141817),
                    ],
              unlocked: unlocked,
              progress: progress,
            ),
          ),
          Icon(
            icon,
            size: size * 0.36,
            color: unlocked
                ? const Color(0xFF1A1407)
                : Colors.white.withValues(alpha: 0.30),
          ),
        ],
      ),
    );
  }
}

class _RubElHizbMedalPainter extends CustomPainter {
  _RubElHizbMedalPainter({
    required this.colors,
    required this.unlocked,
    required this.progress,
  });

  final List<Color> colors;
  final bool unlocked;
  final double progress;

  Path _eightPointStar(Size size, double scale) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final side = (size.shortestSide * 0.68) * scale;
    final rect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: side,
      height: side,
    );

    final sq1 = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)));

    final matrix = Matrix4.identity()
      ..translate(cx, cy)
      ..rotateZ(math.pi / 4)
      ..translate(-cx, -cy);

    final sq2 = sq1.transform(matrix.storage);
    return Path.combine(PathOperation.union, sq1, sq2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = _eightPointStar(size, 1.0);
    final inner = _eightPointStar(size, 0.84);

    // ظل ناعم واقعي (مش توهج نيون)
    if (unlocked) {
      canvas.drawShadow(
        outer,
        Colors.black.withValues(alpha: 0.45),
        6,
        true,
      );
    }

    // الجسم المعدني الخارجي
    final metalPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawPath(outer, metalPaint);

    // الحلقة المحفورة الداخلية
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = unlocked
          ? Colors.white.withValues(alpha: 0.45)
          : Colors.white.withValues(alpha: 0.10);
    canvas.drawPath(inner, innerPaint);

    // لمعة خفيفة من الأعلى (تأثير معدن حقيقي)
    if (unlocked) {
      final sheen = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [
            Colors.white.withValues(alpha: 0.30),
            Colors.transparent,
          ],
        ).createShader(rect);
      canvas.drawPath(inner, sheen);
    }

    // قوس تقدم للوسام المقفول
    if (!unlocked && progress > 0) {
      final center = size.center(Offset.zero);
      final radius = size.shortestSide * 0.46;
      final progressRect = Rect.fromCircle(center: center, radius: radius);

      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = Colors.white.withValues(alpha: 0.08);
      canvas.drawCircle(center, radius, trackPaint);

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFD8B65A).withValues(alpha: 0.85);
      canvas.drawArc(
        progressRect,
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RubElHizbMedalPainter old) =>
      old.unlocked != unlocked || old.progress != progress;
}