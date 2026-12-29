import 'package:flutter/material.dart';

import 'package:sohba/core/theme/app_motion.dart';

/// Crisp tactile press feedback: smoothly scales to [scale] on press and springs
/// back on release without sluggishness.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  bool get _interactive => widget.enabled && widget.onTap != null;

  @override
  void didUpdateWidget(covariant PressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_interactive && _down) {
      _down = false;
    }
  }

  void _setDown(bool value) {
    if (_down == value || !_interactive) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final pressed = _down && _interactive && !reduced;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _interactive ? (_) => _setDown(true) : null,
      onTapCancel: _interactive ? () => _setDown(false) : null,
      onTapUp: _interactive ? (_) => _setDown(false) : null,
      onTap: _interactive ? widget.onTap : null,
      child: AnimatedScale(
        scale: pressed ? widget.scale : 1.0,
        duration: reduced ? Duration.zero : AppMotion.fast,
        curve: AppMotion.curve,
        child: widget.child,
      ),
    );
  }
}