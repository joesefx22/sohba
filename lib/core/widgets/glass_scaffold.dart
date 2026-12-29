import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

/// Shared theme-aware scaffold background used across Sohba screens.
///
/// Adapts its background gradient, subtle ambient glows, and system status/nav
/// bar icon brightness automatically to both Dark Mode and Light Mode.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.useSafeArea = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final isDark = p.isDark;

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: p.background,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: p.surface,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: p.background,
        extendBodyBehindAppBar: true,
        appBar: appBar,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: p.backgroundGradient),
              ),
            ),
            Positioned(
              top: -130,
              right: -105,
              child: IgnorePointer(
                child: _AmbientGlow(
                  size: 340,
                  color: p.emerald,
                  opacity: isDark ? 0.11 : 0.055,
                ),
              ),
            ),
            Positioned(
              top: 390,
              left: -150,
              child: IgnorePointer(
                child: _AmbientGlow(
                  size: 300,
                  color: p.gold,
                  opacity: isDark ? 0.065 : 0.045,
                ),
              ),
            ),
            if (useSafeArea) SafeArea(child: body) else body,
          ],
        ),
      ),
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({
    required this.size,
    required this.color,
    this.opacity = 0.10,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: opacity), Colors.transparent],
        ),
      ),
    );
  }
}
