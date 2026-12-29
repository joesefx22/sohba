import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/features/prayer/prayer_log.dart';

/// Interactive 60fps Islamic floral medallion representing the 5 daily prayers.
///
/// Supports both:
/// - **Large interactive mode** (`PrayerPage`): organic petals with Arabic
///   labels, sector hit-testing (`onPetalTap`), per-petal bloom transitions,
///   pulsing pending halo, and a tasteful 5/5 celebratory burst.
/// - **Compact preview mode** (`HomePage`): clean scaled flower with live
///   bloom transitions and center `X/5` emblem.
///
/// Fully theme-aware via `context.sohba` (`SohbaPalette`).
class PrayerFlowerWidget extends StatefulWidget {
  const PrayerFlowerWidget({
    super.key,
    required this.statuses,
    this.size = 130,
    this.interactive = false,
    this.onPetalTap,
    this.highlightedPrayer,
    this.showLabels = false,
    this.showCenterCount = true,
    this.celebrateOnFull = false,
    this.date,
  });

  final Map<PrayerName, PrayerStatus> statuses;
  final double size;
  final bool interactive;
  final ValueChanged<PrayerName>? onPetalTap;
  final PrayerName? highlightedPrayer;
  final bool showLabels;
  final bool showCenterCount;
  final bool celebrateOnFull;

  /// Optional date represented by [statuses]. Used to distinguish same-day
  /// prayer completion transitions from switching days in the week strip.
  final DateTime? date;

  @override
  State<PrayerFlowerWidget> createState() => _PrayerFlowerWidgetState();
}

class _PrayerFlowerWidgetState extends State<PrayerFlowerWidget>
    with TickerProviderStateMixin {
  /// Session guard ensuring the 5/5 burst fires at most once per prayer day
  /// even across tab switches or rebuilds.
  static final Set<String> _celebratedDayKeys = <String>{};

  late final AnimationController _bloomController;
  late final AnimationController _pulseController;
  late final AnimationController _celebrationController;
  late final AnimationController _tapController;
  late final ConfettiController _confettiController;

  late final Animation<double> _bloomOpacityCurve;
  late final Animation<double> _bloomScaleCurve;

  Map<PrayerName, _PetalVisual> _fromVisuals = {};
  Map<PrayerName, _PetalVisual> _toVisuals = {};

  SohbaPalette? _lastPalette;
  PrayerName? _tappedPrayer;
  int _lastRecordedCount = 0;
  String? _lastDateKey;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _bloomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _bloomOpacityCurve = CurvedAnimation(
      parent: _bloomController,
      curve: Curves.easeOutCubic,
    );
    _bloomScaleCurve = CurvedAnimation(
      parent: _bloomController,
      curve: Curves.easeOutBack,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );

    _celebrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );

    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );

    _confettiController = ConfettiController(
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final palette = context.sohba;
    final reduced = AppMotion.reduced(context);

    if (!_initialized) {
      _initialized = true;
      _lastPalette = palette;
      _toVisuals = _buildTargets(widget.statuses, palette);
      _fromVisuals = Map<PrayerName, _PetalVisual>.from(_toVisuals);
      _bloomController.value = 1.0;
      _lastRecordedCount = _countRecorded(widget.statuses);
      _lastDateKey = _dateKey(widget.date);
      _syncPulse(reduced);
      return;
    }

    if (_lastPalette != palette) {
      _fromVisuals = _currentVisuals();
      _lastPalette = palette;
      _toVisuals = _buildTargets(widget.statuses, palette);
      if (reduced) {
        _bloomController.value = 1.0;
      } else {
        _bloomController.forward(from: 0.0);
      }
    }
    _syncPulse(reduced);
  }

  @override
  void didUpdateWidget(covariant PrayerFlowerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final palette = _lastPalette ?? context.sohba;
    final reduced = AppMotion.reduced(context);

    final statusesChanged = !_sameStatuses(oldWidget.statuses, widget.statuses);
    final newRecordedCount = _countRecorded(widget.statuses);
    final newDateKey = _dateKey(widget.date);
    final sameDay = _lastDateKey == newDateKey;

    if (statusesChanged) {
      _fromVisuals = _currentVisuals();
      _toVisuals = _buildTargets(widget.statuses, palette);
      if (reduced) {
        _bloomController.value = 1.0;
      } else {
        _bloomController.forward(from: 0.0);
      }
    }

    // Trigger tasteful 5/5 celebratory burst strictly once per day transition
    // (never on initial empty-to-loaded hydration or when switching days).
    if (widget.celebrateOnFull &&
        oldWidget.statuses.isNotEmpty &&
        sameDay &&
        _lastRecordedCount < 5 &&
        newRecordedCount == 5 &&
        !_celebratedDayKeys.contains(newDateKey)) {
      _celebratedDayKeys.add(newDateKey);
      if (!reduced) {
        HapticFeedback.mediumImpact();
        _celebrationController.forward(from: 0.0);
        _confettiController.play();
      }
    }

    _lastRecordedCount = newRecordedCount;
    _lastDateKey = newDateKey;
    _syncPulse(reduced);
  }

  void _syncPulse(bool reduced) {
    final hasPending = widget.statuses.values.any(
      (s) => s == PrayerStatus.pending,
    );
    if (hasPending && !reduced) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _bloomController.dispose();
    _pulseController.dispose();
    _celebrationController.dispose();
    _tapController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  bool get _isInteractive => widget.interactive || widget.onPetalTap != null;

  int _countRecorded(Map<PrayerName, PrayerStatus> map) {
    var count = 0;
    for (final p in PrayerName.values) {
      if (map[p]?.isRecorded ?? false) count++;
    }
    return count;
  }

  String _dateKey(DateTime? d) {
    final target = d ?? DateTime.now();
    return '${target.year}-${target.month.toString().padLeft(2, '0')}-'
        '${target.day.toString().padLeft(2, '0')}';
  }

  bool _sameStatuses(
    Map<PrayerName, PrayerStatus> a,
    Map<PrayerName, PrayerStatus> b,
  ) {
    for (final p in PrayerName.values) {
      if ((a[p] ?? PrayerStatus.upcoming) != (b[p] ?? PrayerStatus.upcoming)) {
        return false;
      }
    }
    return true;
  }

  Map<PrayerName, _PetalVisual> _buildTargets(
    Map<PrayerName, PrayerStatus> statuses,
    SohbaPalette p,
  ) {
    return {
      for (final prayer in PrayerName.values)
        prayer: _PetalVisual.forStatus(
          prayer: prayer,
          status: statuses[prayer] ?? PrayerStatus.upcoming,
          palette: p,
        ),
    };
  }

  Map<PrayerName, _PetalVisual> _currentVisuals() {
    final tColor = _bloomOpacityCurve.value.clamp(0.0, 1.0);
    final tScale = _bloomScaleCurve.value;
    return {
      for (final prayer in PrayerName.values)
        prayer: _PetalVisual.lerp(
          _fromVisuals[prayer] ?? _toVisuals[prayer]!,
          _toVisuals[prayer]!,
          tColor: tColor,
          tScale: tScale,
        ),
    };
  }

  void _handleTapUp(TapUpDetails details) {
    if (!_isInteractive || widget.onPetalTap == null) return;

    final center = Offset(widget.size / 2, widget.size / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);

    final flowerRadius = _flowerRadius;
    final innerDeadZone = flowerRadius * 0.24;
    final outerHitRadius = widget.showLabels
        ? widget.size * 0.50
        : flowerRadius * 1.12;

    if (dist < innerDeadZone || dist > outerHitRadius) return;

    final angle = math.atan2(dy, dx);
    const sector = (2 * math.pi) / 5;
    var normalized = (angle - (-math.pi / 2 - sector / 2)) % (2 * math.pi);
    if (normalized < 0) normalized += 2 * math.pi;

    final index = (normalized / sector).floor().clamp(0, 4);
    final tapped = PrayerName.values[index];

    HapticFeedback.selectionClick();
    setState(() => _tappedPrayer = tapped);
    if (!AppMotion.reduced(context)) {
      _tapController.forward(from: 0.0);
    }
    widget.onPetalTap?.call(tapped);
  }

  double get _flowerRadius =>
      widget.showLabels ? widget.size * 0.335 : widget.size * 0.455;

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final recordedCount = _countRecorded(widget.statuses);
    final isFullDay = recordedCount == 5;
    final flowerRadius = _flowerRadius;
    final medallionDiameter = flowerRadius * 0.64;

    final flowerVisual = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([
              _bloomController,
              _pulseController,
              _celebrationController,
              _tapController,
            ]),
            builder: (context, _) {
              final visuals = _currentVisuals();
              final pulse = Curves.easeInOutSine.transform(
                _pulseController.value,
              );
              final burst = Curves.easeOutCubic.transform(
                _celebrationController.value,
              );
              final tapProgress = Curves.easeOutCubic.transform(
                _tapController.value,
              );

              return CustomPaint(
                size: Size.square(widget.size),
                painter: _PrayerFlowerPainter(
                  visuals: visuals,
                  statuses: widget.statuses,
                  palette: palette,
                  flowerRadius: flowerRadius,
                  pulse: pulse,
                  isFullDay: isFullDay,
                  celebrationBurst:
                      _celebrationController.isAnimating ? burst : 0.0,
                  highlightedPrayer: widget.highlightedPrayer,
                  tappedPrayer:
                      _tapController.isAnimating ? _tappedPrayer : null,
                  tapProgress: tapProgress,
                  showLabels: widget.showLabels,
                  compact: widget.size < 110,
                ),
              );
            },
          ),
          if (widget.celebrateOnFull)
            IgnorePointer(
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 16,
                emissionFrequency: 0.08,
                maxBlastForce: 11,
                minBlastForce: 4,
                gravity: 0.22,
                particleDrag: 0.06,
                colors: [
                  palette.goldBright,
                  palette.gold,
                  palette.emerald,
                  palette.mint,
                ],
              ),
            ),
          if (widget.showCenterCount)
            IgnorePointer(
              child: _CenterMedallion(
                recordedCount: recordedCount,
                diameter: medallionDiameter,
                palette: palette,
                isFullDay: isFullDay,
              ),
            ),
        ],
      ),
    );

    if (!_isInteractive) {
      return Semantics(
        label: 'وردة الصلوات: $recordedCount من 5 صلوات مسجّلة',
        child: flowerVisual,
      );
    }

    return Semantics(
      label: 'وردة الصلوات التفاعلية: $recordedCount من 5 صلوات مسجّلة',
      hint: 'اضغط على أي بتلة للانتقال إلى صلاتها',
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: _handleTapUp,
        child: flowerVisual,
      ),
    );
  }
}

class _CenterMedallion extends StatelessWidget {
  const _CenterMedallion({
    required this.recordedCount,
    required this.diameter,
    required this.palette,
    required this.isFullDay,
  });

  final int recordedCount;
  final double diameter;
  final SohbaPalette palette;
  final bool isFullDay;

  @override
  Widget build(BuildContext context) {
    final isCompact = diameter < 32;
    final countFontSize = (diameter * 0.34).clamp(9.5, 17.0);
    final denomFontSize = (diameter * 0.24).clamp(8.0, 12.0);
    final accentColor = isFullDay
        ? palette.goldBright
        : recordedCount > 0
            ? (palette.isDark ? palette.mint : palette.emerald)
            : palette.textSecondary;

    final borderColor = isFullDay
        ? palette.goldBright
        : recordedCount > 0
            ? (palette.isDark ? palette.gold : palette.emerald)
                .withValues(alpha: 0.65)
            : palette.border;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: isFullDay
              ? [
                  palette.goldSoft,
                  palette.isDark ? palette.surfaceElevated : palette.surface,
                ]
              : [
                  palette.isDark ? palette.surfaceElevated : palette.surface,
                  palette.surface,
                ],
        ),
        border: Border.all(
          color: borderColor,
          width: isFullDay ? (isCompact ? 1.5 : 2.1) : (isCompact ? 1.1 : 1.4),
        ),
        boxShadow: [
          BoxShadow(
            color: (isFullDay ? palette.gold : palette.cardShadow).withValues(
              alpha: isFullDay ? (palette.isDark ? 0.34 : 0.26) : 0.22,
            ),
            blurRadius: isFullDay ? 12 : 6,
            spreadRadius: isFullDay ? 1 : 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.72, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: Row(
          key: ValueKey<int>(recordedCount),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '$recordedCount',
              style: AppText.numberSmall.copyWith(
                fontSize: countFontSize,
                fontWeight: FontWeight.w900,
                color: accentColor,
                height: 1.0,
              ),
            ),
            Text(
              '/5',
              style: AppText.label.copyWith(
                fontSize: denomFontSize,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class _PetalVisual {
  const _PetalVisual({
    required this.scale,
    required this.fillOpacity,
    required this.glow,
    required this.mosqueStar,
    required this.pendingPulseWeight,
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
  });

  final double scale;
  final double fillOpacity;
  final double glow;
  final double mosqueStar;
  final double pendingPulseWeight;
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;

  factory _PetalVisual.forStatus({
    required PrayerName prayer,
    required PrayerStatus status,
    required SohbaPalette palette,
  }) {
    final petalColor = prayer.themedColor(palette);

    switch (status) {
      case PrayerStatus.mosque:
        return _PetalVisual(
          scale: 1.0,
          fillOpacity: 1.0,
          glow: 1.0,
          mosqueStar: 1.0,
          pendingPulseWeight: 0.0,
          fillColor: petalColor,
          borderColor: palette.goldBright,
          borderWidth: 1.8,
        );
      case PrayerStatus.congregation:
        return _PetalVisual(
          scale: 0.90,
          fillOpacity: 0.88,
          glow: 0.35,
          mosqueStar: 0.0,
          pendingPulseWeight: 0.0,
          fillColor: petalColor,
          borderColor: Color.lerp(
            petalColor,
            palette.isDark ? palette.textPrimary : palette.surface,
            0.35,
          )!,
          borderWidth: 1.25,
        );
      case PrayerStatus.individual:
        return _PetalVisual(
          scale: 0.79,
          fillOpacity: 0.45,
          glow: 0.08,
          mosqueStar: 0.0,
          pendingPulseWeight: 0.0,
          fillColor: petalColor,
          borderColor: petalColor.withValues(alpha: 0.72),
          borderWidth: 1.15,
        );
      case PrayerStatus.pending:
        return _PetalVisual(
          scale: 0.84,
          fillOpacity: palette.isDark ? 0.18 : 0.14,
          glow: 0.0,
          mosqueStar: 0.0,
          pendingPulseWeight: 1.0,
          fillColor: Color.lerp(petalColor, palette.gold, 0.35)!,
          borderColor: palette.gold.withValues(alpha: 0.85),
          borderWidth: 1.4,
        );
      case PrayerStatus.upcoming:
        return _PetalVisual(
          scale: 0.73,
          fillOpacity: palette.isDark ? 0.38 : 0.55,
          glow: 0.0,
          mosqueStar: 0.0,
          pendingPulseWeight: 0.0,
          fillColor: palette.surfaceMuted,
          borderColor: palette.border,
          borderWidth: 1.15,
        );
      case PrayerStatus.qada:
        return _PetalVisual(
          scale: 0.78,
          fillOpacity: palette.isDark ? 0.36 : 0.30,
          glow: 0.0,
          mosqueStar: 0.0,
          pendingPulseWeight: 0.0,
          fillColor: palette.qada,
          borderColor: palette.qada.withValues(alpha: 0.85),
          borderWidth: 1.3,
        );
      case PrayerStatus.missed:
        return _PetalVisual(
          scale: 0.75,
          fillOpacity: palette.isDark ? 0.22 : 0.17,
          glow: 0.0,
          mosqueStar: 0.0,
          pendingPulseWeight: 0.0,
          fillColor: palette.missed,
          borderColor: palette.missed.withValues(alpha: 0.78),
          borderWidth: 1.35,
        );
    }
  }

  static double _lerpNum(double x, double y, double t) => x + (y - x) * t;

  static _PetalVisual lerp(
    _PetalVisual a,
    _PetalVisual b, {
    required double tColor,
    required double tScale,
  }) {
    final safeScaleT = b.scale >= a.scale ? tScale : tColor;
    return _PetalVisual(
      scale: _lerpNum(a.scale, b.scale, safeScaleT).clamp(0.55, 1.08),
      fillOpacity: _lerpNum(a.fillOpacity, b.fillOpacity, tColor).clamp(0, 1),
      glow: _lerpNum(a.glow, b.glow, tColor).clamp(0, 1),
      mosqueStar: _lerpNum(a.mosqueStar, b.mosqueStar, tColor).clamp(0, 1),
      pendingPulseWeight:
          _lerpNum(a.pendingPulseWeight, b.pendingPulseWeight, tColor)
              .clamp(0, 1),
      fillColor: Color.lerp(a.fillColor, b.fillColor, tColor) ?? b.fillColor,
      borderColor:
          Color.lerp(a.borderColor, b.borderColor, tColor) ?? b.borderColor,
      borderWidth: _lerpNum(a.borderWidth, b.borderWidth, tColor),
    );
  }
}

class _PrayerFlowerPainter extends CustomPainter {
  const _PrayerFlowerPainter({
    required this.visuals,
    required this.statuses,
    required this.palette,
    required this.flowerRadius,
    required this.pulse,
    required this.isFullDay,
    required this.celebrationBurst,
    required this.highlightedPrayer,
    required this.tappedPrayer,
    required this.tapProgress,
    required this.showLabels,
    required this.compact,
  });

  final Map<PrayerName, _PetalVisual> visuals;
  final Map<PrayerName, PrayerStatus> statuses;
  final SohbaPalette palette;
  final double flowerRadius;
  final double pulse;
  final bool isFullDay;
  final double celebrationBurst;
  final PrayerName? highlightedPrayer;
  final PrayerName? tappedPrayer;
  final double tapProgress;
  final bool showLabels;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1) Ambient 5/5 golden radial glow behind the flower
    if (isFullDay) {
      final glowRadius = flowerRadius * (1.14 + 0.06 * math.sin(pulse * math.pi));
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            palette.goldBright.withValues(alpha: palette.isDark ? 0.24 : 0.22),
            palette.gold.withValues(alpha: palette.isDark ? 0.10 : 0.08),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
      canvas.drawCircle(center, glowRadius, glowPaint);
    }

    // 2) Expanding golden ring burst on 5/5 transition
    if (celebrationBurst > 0.0 && celebrationBurst < 1.0) {
      final ringRadius = flowerRadius * (0.45 + 0.80 * celebrationBurst);
      final ringAlpha = (1.0 - celebrationBurst).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        ringRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.4 * (1.0 - celebrationBurst)).clamp(0.8, 3.4)
          ..color = palette.goldBright.withValues(alpha: 0.72 * ringAlpha),
      );
    }

    // 3) Subtle geometric guide halo connecting the 5 petals
    canvas.drawCircle(
      center,
      flowerRadius * 0.56,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 0.75 : 1.0
        ..color = palette.border.withValues(alpha: palette.isDark ? 0.45 : 0.65),
    );

    // 4) Draw 5 organic Islamic-arch petals
    final innerStart = flowerRadius * 0.25;
    final maxPetalLength = flowerRadius * 0.76;
    final maxPetalHalfWidth = flowerRadius * 0.30;

    for (var i = 0; i < PrayerName.values.length; i++) {
      final prayer = PrayerName.values[i];
      final visual = visuals[prayer]!;
      final angle = -math.pi / 2 + (i * 2 * math.pi / 5);
      final isHighlighted = highlightedPrayer == prayer;
      final isTapped = tappedPrayer == prayer;

      final tapBoost = isTapped
          ? math.sin(tapProgress * math.pi) * 0.08
          : 0.0;
      final pulseBoost = visual.pendingPulseWeight * (0.045 * pulse);
      final highlightBoost = isHighlighted ? 0.05 : 0.0;
      final effectiveScale = visual.scale + tapBoost + pulseBoost + highlightBoost;

      final length = maxPetalLength * effectiveScale;
      final halfW = maxPetalHalfWidth * effectiveScale;
      final petalPath = _buildOrganicPetalPath(
        innerStart: innerStart,
        length: length,
        halfWidth: halfW,
      );

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);

      // Pending continuous golden breathing halo
      if (visual.pendingPulseWeight > 0.01) {
        final haloAlpha =
            visual.pendingPulseWeight *
            (0.18 + 0.34 * pulse) *
            (palette.isDark ? 1.0 : 0.85);
        final haloPath = _buildOrganicPetalPath(
          innerStart: innerStart * 0.94,
          length: length * (1.06 + 0.06 * pulse),
          halfWidth: halfW * (1.14 + 0.10 * pulse),
        );
        canvas.drawPath(
          haloPath,
          Paint()
            ..color = palette.goldBright.withValues(alpha: haloAlpha)
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              compact ? 3.5 : 7.0,
            ),
        );
      }

      // Mosque or Highlighted ambient aura
      if (visual.glow > 0.05 || isHighlighted) {
        final auraColor = isHighlighted
            ? palette.goldBright
            : (visual.mosqueStar > 0.5 ? palette.gold : visual.fillColor);
        final auraAlpha = isHighlighted
            ? 0.36
            : visual.glow * (palette.isDark ? 0.24 : 0.16);
        canvas.drawPath(
          petalPath,
          Paint()
            ..color = auraColor.withValues(alpha: auraAlpha)
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              compact ? 3.0 : 6.0,
            ),
        );
      }

      // Petal fill with soft directional depth gradient
      final fillAlpha = visual.fillOpacity.clamp(0.0, 1.0);
      if (fillAlpha > 0.005) {
        final tipColor = Color.lerp(
          visual.fillColor,
          palette.isDark ? palette.textPrimary : Colors.white,
          visual.mosqueStar > 0.5 ? 0.18 : 0.08,
        )!;
        final baseColor = Color.lerp(
          visual.fillColor,
          palette.background,
          palette.isDark ? 0.20 : 0.06,
        )!;

        final fillPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              baseColor.withValues(alpha: fillAlpha),
              visual.fillColor.withValues(alpha: fillAlpha),
              tipColor.withValues(alpha: fillAlpha),
            ],
            stops: const [0.0, 0.58, 1.0],
          ).createShader(
            Rect.fromLTRB(innerStart, -halfW, innerStart + length, halfW),
          );
        canvas.drawPath(petalPath, fillPaint);
      }

      // Delicate inner Islamic vein/highlight crease for recorded petals
      if (visual.fillOpacity > 0.4 && !compact) {
        final ribStart = innerStart + length * 0.22;
        final ribEnd = innerStart + length * 0.72;
        canvas.drawLine(
          Offset(ribStart, 0),
          Offset(ribEnd, 0),
          Paint()
            ..strokeWidth = 1.0
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(
              alpha: 0.24 * visual.fillOpacity,
            ),
        );
      }

      // Crisp petal outline
      final borderWidth = (compact ? visual.borderWidth * 0.78 : visual.borderWidth) +
          (isHighlighted ? 0.8 : 0.0);
      final outlineColor = isHighlighted
          ? palette.goldBright
          : visual.pendingPulseWeight > 0.5
              ? Color.lerp(
                  visual.borderColor,
                  palette.goldBright,
                  pulse * 0.75,
                )!
              : visual.borderColor;
      canvas.drawPath(
        petalPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..strokeJoin = StrokeJoin.round
          ..color = outlineColor,
      );

      // Subtle golden star / sparkle emblem on `mosque` petals
      if (visual.mosqueStar > 0.05) {
        final starCenter = Offset(innerStart + length * 0.66, 0);
        final starRadius = (compact ? 2.4 : 4.2) * visual.mosqueStar;
        final starColor = palette.isDark
            ? palette.goldBright
            : SohbaPalette.dark.goldBright;
        _drawFourPointSparkle(
          canvas: canvas,
          center: starCenter,
          radius: starRadius,
          color: starColor.withValues(alpha: 0.96 * visual.mosqueStar),
        );
      }

      canvas.restore();

      // 5) Optional Arabic prayer name label positioned cleanly outside the petal
      if (showLabels) {
        final status = statuses[prayer] ?? PrayerStatus.upcoming;
        _drawPrayerLabel(
          canvas: canvas,
          center: center,
          angle: angle,
          labelRadius: flowerRadius + 15.5,
          prayer: prayer,
          status: status,
          isHighlighted: isHighlighted,
        );
      }
    }
  }

  /// Organic pointed Islamic-arch / lotus petal oriented along `+x`.
  Path _buildOrganicPetalPath({
    required double innerStart,
    required double length,
    required double halfWidth,
  }) {
    final tipX = innerStart + length;
    return Path()
      ..moveTo(innerStart, 0)
      ..cubicTo(
        innerStart + length * 0.24,
        -halfWidth * 1.04,
        innerStart + length * 0.68,
        -halfWidth * 0.92,
        tipX,
        0,
      )
      ..cubicTo(
        innerStart + length * 0.68,
        halfWidth * 0.92,
        innerStart + length * 0.24,
        halfWidth * 1.04,
        innerStart,
        0,
      )
      ..close();
  }

  void _drawFourPointSparkle({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final inner = radius * 0.32;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy - inner * 0.4,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy + inner * 0.4,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy + inner * 0.4,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy - inner * 0.4,
        center.dx,
        center.dy - radius,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = color);
    canvas.drawCircle(
      center,
      radius * 0.28,
      Paint()..color = Colors.white.withValues(alpha: color.a * 0.85),
    );
  }

  void _drawPrayerLabel({
    required Canvas canvas,
    required Offset center,
    required double angle,
    required double labelRadius,
    required PrayerName prayer,
    required PrayerStatus status,
    required bool isHighlighted,
  }) {
    final isActive = status.isRecorded || status == PrayerStatus.pending;
    final textColor = isHighlighted
        ? palette.goldBright
        : status == PrayerStatus.missed
            ? palette.missed
            : status == PrayerStatus.qada
                ? palette.qada
                : isActive
                    ? palette.textPrimary
                    : palette.textSecondary;

    final tp = TextPainter(
      text: TextSpan(
        text: prayer.arabicName,
        style: AppText.label.copyWith(
          fontSize: 10.5,
          fontWeight: isHighlighted || status.isRecorded
              ? FontWeight.w800
              : FontWeight.w600,
          color: textColor,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();

    final lx = center.dx + math.cos(angle) * labelRadius;
    final ly = center.dy + math.sin(angle) * labelRadius;
    tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant _PrayerFlowerPainter old) =>
      old.visuals != visuals ||
      old.statuses != statuses ||
      old.palette != palette ||
      old.flowerRadius != flowerRadius ||
      old.pulse != pulse ||
      old.isFullDay != isFullDay ||
      old.celebrationBurst != celebrationBurst ||
      old.highlightedPrayer != highlightedPrayer ||
      old.tappedPrayer != tappedPrayer ||
      old.tapProgress != tapProgress ||
      old.showLabels != showLabels ||
      old.compact != compact;
}
