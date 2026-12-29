import 'package:flutter/material.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';

/// Smoothly interpolates numeric displays whenever [value] updates.
///
/// Preserves exact formatting and theme typography across both Dark and Light
/// modes while respecting system reduced-motion settings.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    this.decimals = 0,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final num value;
  final int decimals;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration? duration;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final effectiveDuration = AppMotion.reduced(context)
        ? Duration.zero
        : (duration ?? AppMotion.number);
    final effectiveStyle = style ??
        AppText.numberMedium.copyWith(
          fontSize: 28,
          color: p.textPrimary,
        );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: effectiveDuration,
      curve: AppMotion.curve,
      builder: (_, v, _) {
        final formatted =
            decimals <= 0 ? v.round().toString() : v.toStringAsFixed(decimals);
        return Text(
          '$prefix$formatted$suffix',
          style: effectiveStyle,
          maxLines: maxLines,
          overflow: overflow,
          textAlign: textAlign,
        );
      },
    );
  }
}
