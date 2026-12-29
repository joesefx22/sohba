import 'package:flutter/material.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

/// Visual hierarchy variants for [SohbaCard].
enum SohbaCardVariant { standard, featured, accent }

/// Unified, theme-aware card component for Sohba.
///
/// Replaces both legacy `GlassContainer` and `RibbonCard`:
/// - **Dark Mode**: Deep emerald surface with a subtle translucent sheen and
///   refined gold/accent borders.
/// - **Light Mode**: Crisp white surface with a clean `#DFE7E1` hairline border
///   (or subtle accent border) and soft ambient elevation shadow.
class SohbaCard extends StatelessWidget {
  /// Standard content card.
  const SohbaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 20,
    this.onTap,
    this.tintColor,
    this.borderColor,
    this.accent,
    this.showRibbon = false,
  }) : variant = SohbaCardVariant.standard;

  /// Hero / milestone card with elevated glow and subtle diagonal ribbon sheen.
  const SohbaCard.featured({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius = 24,
    this.onTap,
    this.tintColor,
    this.borderColor,
    this.accent,
    this.showRibbon = true,
  }) : variant = SohbaCardVariant.featured;

  /// Accent-bordered card tinted subtly with [accent].
  const SohbaCard.accent({
    super.key,
    required this.child,
    required Color this.accent,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 20,
    this.onTap,
    this.tintColor,
    this.borderColor,
    this.showRibbon = false,
  }) : variant = SohbaCardVariant.accent;

  final Widget child;
  final SohbaCardVariant variant;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? tintColor;
  final Color? borderColor;
  final Color? accent;
  final bool showRibbon;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final isDark = p.isDark;
    final radius = BorderRadius.circular(borderRadius);
    final resolvedAccent = accent ?? p.gold;

    final Decoration backgroundDecoration = _buildBackground(
      p: p,
      isDark: isDark,
      accent: resolvedAccent,
    );

    final Color resolvedBorder = _buildBorderColor(
      p: p,
      isDark: isDark,
      accent: resolvedAccent,
    );

    final double borderWidth = variant == SohbaCardVariant.featured ? 1.15 : 1.0;

    final List<BoxShadow> shadows = _buildShadows(
      p: p,
      isDark: isDark,
      accent: resolvedAccent,
    );

    final Widget inner = padding == EdgeInsets.zero
        ? child
        : Padding(padding: padding, child: child);

    final Widget body = Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(decoration: backgroundDecoration),
        ),
        if (showRibbon)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SohbaRibbonPainter(
                  accent: resolvedAccent,
                  highlight: isDark ? p.goldBright : resolvedAccent,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        Material(
          type: MaterialType.transparency,
          child: onTap == null
              ? inner
              : InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  splashColor: resolvedAccent.withValues(alpha: 0.10),
                  highlightColor: resolvedAccent.withValues(alpha: 0.05),
                  child: inner,
                ),
        ),
      ],
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: resolvedBorder, width: borderWidth),
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: body,
      ),
    );
  }

  Decoration _buildBackground({
    required SohbaPalette p,
    required bool isDark,
    required Color accent,
  }) {
    if (isDark) {
      if (tintColor != null) {
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(tintColor!, p.surfaceElevated),
              Color.alphaBlend(
                tintColor!.withValues(alpha: tintColor!.a * 0.5),
                p.surface,
              ),
            ],
          ),
        );
      }

      switch (variant) {
        case SohbaCardVariant.standard:
          return BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                p.surfaceElevated.withValues(alpha: 0.84),
                p.surface.withValues(alpha: 0.96),
              ],
            ),
          );
        case SohbaCardVariant.featured:
          return BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                p.surfaceElevated,
                p.surface,
                Color.alphaBlend(accent.withValues(alpha: 0.10), p.surface),
              ],
            ),
          );
        case SohbaCardVariant.accent:
          return BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                p.surfaceElevated.withValues(alpha: 0.92),
                p.surface,
                Color.alphaBlend(accent.withValues(alpha: 0.08), p.surface),
              ],
            ),
          );
      }
    }

    // Light Mode — crisp white with refined subtle tint where appropriate.
    if (tintColor != null) {
      return BoxDecoration(
        color: Color.alphaBlend(tintColor!, p.surface),
      );
    }

    switch (variant) {
      case SohbaCardVariant.standard:
        return BoxDecoration(color: p.surface);
      case SohbaCardVariant.featured:
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.surface,
              Color.alphaBlend(accent.withValues(alpha: 0.045), p.surface),
            ],
          ),
        );
      case SohbaCardVariant.accent:
        return BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              p.surface,
              Color.alphaBlend(accent.withValues(alpha: 0.03), p.surface),
            ],
          ),
        );
    }
  }

  Color _buildBorderColor({
    required SohbaPalette p,
    required bool isDark,
    required Color accent,
  }) {
    if (borderColor != null) return borderColor!;
    switch (variant) {
      case SohbaCardVariant.standard:
        return isDark ? p.border : p.border;
      case SohbaCardVariant.featured:
        return accent.withValues(alpha: isDark ? 0.48 : 0.36);
      case SohbaCardVariant.accent:
        return accent.withValues(alpha: isDark ? 0.38 : 0.28);
    }
  }

  List<BoxShadow> _buildShadows({
    required SohbaPalette p,
    required bool isDark,
    required Color accent,
  }) {
    if (isDark) {
      switch (variant) {
        case SohbaCardVariant.standard:
          return [
            BoxShadow(
              color: p.cardShadow.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ];
        case SohbaCardVariant.featured:
          return [
            BoxShadow(
              color: accent.withValues(alpha: 0.14),
              blurRadius: 22,
              spreadRadius: -4,
            ),
            BoxShadow(
              color: p.cardShadow,
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ];
        case SohbaCardVariant.accent:
          return [
            BoxShadow(
              color: accent.withValues(alpha: 0.09),
              blurRadius: 16,
              spreadRadius: -4,
            ),
            BoxShadow(
              color: p.cardShadow.withValues(alpha: 0.45),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ];
      }
    }

    // Light Mode — clean soft ambient elevation.
    switch (variant) {
      case SohbaCardVariant.standard:
        return [
          BoxShadow(
            color: p.cardShadow.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];
      case SohbaCardVariant.featured:
        return [
          BoxShadow(
            color: accent.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: p.cardShadow.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ];
      case SohbaCardVariant.accent:
        return [
          BoxShadow(
            color: p.cardShadow.withValues(alpha: 0.065),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];
    }
  }
}

class _SohbaRibbonPainter extends CustomPainter {
  const _SohbaRibbonPainter({
    required this.accent,
    required this.highlight,
    required this.isDark,
  });

  final Color accent;
  final Color highlight;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final intensity = isDark ? 1.0 : 0.45;

    final ribbon = Path()
      ..moveTo(w * 0.60, h * 1.08)
      ..cubicTo(w * 0.76, h * 0.88, w * 0.81, h * 0.70, w * 1.08, h * 0.56)
      ..lineTo(w * 1.08, h * 0.80)
      ..cubicTo(w * 0.89, h * 0.91, w * 0.86, h * 1.03, w * 0.70, h * 1.08)
      ..close();

    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          accent.withValues(alpha: 0.02 * intensity),
          accent.withValues(alpha: 0.14 * intensity),
          highlight.withValues(alpha: 0.20 * intensity),
          accent.withValues(alpha: 0.03 * intensity),
        ],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Offset.zero & size);
    canvas.drawPath(ribbon, paint);

    final edge = Path()
      ..moveTo(w * 0.55, h * 1.01)
      ..cubicTo(w * 0.72, h * 0.84, w * 0.84, h * 0.70, w * 1.04, h * 0.59);
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.05
        ..shader = LinearGradient(
          colors: [
            accent.withValues(alpha: 0.04 * intensity),
            highlight.withValues(alpha: 0.48 * intensity),
            accent.withValues(alpha: 0.10 * intensity),
          ],
        ).createShader(Offset.zero & size),
    );

    final counter = Path()
      ..moveTo(-w * 0.06, h * 0.80)
      ..cubicTo(w * 0.10, h * 0.65, w * 0.15, h * 0.60, w * 0.25, h * 0.54);
    canvas.drawPath(
      counter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.65
        ..color = accent.withValues(alpha: 0.10 * intensity),
    );
  }

  @override
  bool shouldRepaint(covariant _SohbaRibbonPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.highlight != highlight ||
      oldDelegate.isDark != isDark;
}
