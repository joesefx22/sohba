import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Unified, lightweight motion language for the entire Sohba app.
class AppMotion {
  AppMotion._();

  // Standardized core durations
  static const fast = Duration(milliseconds: 160);
  static const normal = Duration(milliseconds: 260);
  static const gentle = Duration(milliseconds: 420);

  // Standardized curves
  static const curve = Curves.easeOutCubic;
  static const emphasizedCurve = Curves.easeOutBack;

  // Semantic duration aliases mapped onto the core motion scale
  static const page = normal;
  static const card = normal;
  static const press = fast;
  static const number = gentle;
  static const success = Duration(milliseconds: 1000);
  static const stagger = Duration(milliseconds: 45);

  static bool reduced(BuildContext c) => MediaQuery.disableAnimationsOf(c);

  /// Mount-only fade + subtle vertical slide entrance, staggered by [index].
  ///
  /// Uses a stateful [SohbaEntrance] so rebuilds, state updates, or tab
  /// switches never re-trigger or flicker the animation.
  static Widget entrance(
    BuildContext context,
    Widget child, {
    int index = 0,
    Key? key,
    double slideOffset = 10,
  }) {
    if (reduced(context)) return child;
    return SohbaEntrance(
      key: key,
      index: index,
      slideOffset: slideOffset,
      child: child,
    );
  }

  /// Streak pulse: 1.0 -> 1.08 -> 1.0.
  static Widget pulse(BuildContext context, Widget child, {Object? trigger}) {
    if (reduced(context)) return child;
    return child
        .animate(key: ValueKey(trigger))
        .scale(
          begin: const Offset(1, 1),
          end: const Offset(1.08, 1.08),
          duration: fast,
          curve: curve,
        )
        .then()
        .scale(
          begin: const Offset(1.08, 1.08),
          end: const Offset(1, 1),
          duration: normal,
          curve: curve,
        );
  }
}

/// Lightweight, mount-only entrance animation (fade + subtle upward glide).
///
/// Plays once when mounted and stays settled at `1.0` across all subsequent
/// parent rebuilds, provider updates, or `IndexedStack` tab switches.
class SohbaEntrance extends StatefulWidget {
  const SohbaEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.slideOffset = 10,
    this.duration = AppMotion.gentle,
  });

  final Widget child;
  final int index;
  final double slideOffset;
  final Duration duration;

  @override
  State<SohbaEntrance> createState() => _SohbaEntranceState();
}

class _SohbaEntranceState extends State<SohbaEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delayMs = AppMotion.stagger.inMilliseconds * widget.index.clamp(0, 5);
    final durationMs = widget.duration.inMilliseconds;
    final totalMs = delayMs + durationMs;

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    );

    final startFraction = totalMs == 0 ? 0.0 : delayMs / totalMs;
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(startFraction, 1.0, curve: AppMotion.curve),
    );
    _controller.addStatusListener(_onStatusChanged);
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      // Unwrap Opacity/Transform layers once settled to keep scrolling lean.
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isCompleted) return widget.child;

    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (_, child) {
        final t = _progress.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.slideOffset * (1.0 - t)),
            child: child,
          ),
        );
      },
    );
  }
}