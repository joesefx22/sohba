import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

/// نجمة إسلامية ثمانية الأضلاع (ربع الحزب ۞) كوسام مع عمق معدني حقيقي.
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
    final p = context.sohba;
    final lockedColors = p.isDark
        ? [p.surfaceElevated, p.surface, p.background]
        : [p.surfaceElevated, p.surfaceMuted, p.border];

    final sampleColor = tierColors.length > 1
        ? tierColors[1]
        : (tierColors.isNotEmpty ? tierColors.first : p.gold);
    final unlockedIconColor =
        ThemeData.estimateBrightnessForColor(sampleColor) == Brightness.dark
            ? Colors.white
            : (p.isDark ? p.textOnAccent : p.textPrimary);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RubElHizbMedalPainter(
              colors: unlocked ? tierColors : lockedColors,
              unlocked: unlocked,
              progress: progress,
              accentColor: p.gold,
              trackColor: p.progressTrack,
              isDark: p.isDark,
            ),
          ),
          Icon(
            icon,
            size: size * 0.36,
            color: unlocked
                ? unlockedIconColor
                : p.textSecondary.withValues(alpha: 0.45),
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
    required this.accentColor,
    required this.trackColor,
    required this.isDark,
  });

  final List<Color> colors;
  final bool unlocked;
  final double progress;
  final Color accentColor;
  final Color trackColor;
  final bool isDark;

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
      ..translateByDouble(cx, cy, 0.0, 1.0)
      ..rotateZ(math.pi / 4)
      ..translateByDouble(-cx, -cy, 0.0, 1.0);

    final sq2 = sq1.transform(matrix.storage);
    return Path.combine(PathOperation.union, sq1, sq2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = _eightPointStar(size, 1.0);
    final inner = _eightPointStar(size, 0.84);

    if (unlocked) {
      canvas.drawShadow(
        outer,
        Colors.black.withValues(alpha: isDark ? 0.45 : 0.22),
        6,
        true,
      );
    }

    final metalPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawPath(outer, metalPaint);

    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = unlocked
          ? Colors.white.withValues(alpha: 0.45)
          : (isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.08));
    canvas.drawPath(inner, innerPaint);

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

    if (!unlocked && progress > 0) {
      final center = size.center(Offset.zero);
      final radius = size.shortestSide * 0.46;
      final progressRect = Rect.fromCircle(center: center, radius: radius);

      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = trackColor;
      canvas.drawCircle(center, radius, trackPaint);

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = accentColor.withValues(alpha: 0.88);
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
      old.unlocked != unlocked ||
      old.progress != progress ||
      old.isDark != isDark ||
      old.accentColor != accentColor;
}
