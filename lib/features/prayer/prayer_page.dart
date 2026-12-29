import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/animated_number.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/press_scale.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'prayer_log.dart';
import 'prayer_provider.dart';
import 'prayer_sync_coordinator.dart';
import 'widgets/prayer_flower.dart';

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  final Map<PrayerName, GlobalKey> _cardKeys = {
    for (final p in PrayerName.values) p: GlobalKey(),
  };
  final Set<PrayerName> _busyPrayers = <PrayerName>{};

  PrayerName? _highlightedPrayer;
  Timer? _highlightTimer;

  String? _inlineFeedbackText;
  Color? _inlineFeedbackAccent;
  int _inlineFeedbackToken = 0;
  Timer? _feedbackTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PrayerProvider>().load();
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _onPetalTap(PrayerName prayerName) {
    _highlightTimer?.cancel();
    setState(() => _highlightedPrayer = prayerName);

    final targetContext = _cardKeys[prayerName]?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: AppMotion.gentle,
        curve: AppMotion.curve,
        alignment: 0.25,
      );
    }

    _highlightTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() => _highlightedPrayer = null);
      }
    });
  }

  void _showInlineBadge(String text, Color accent) {
    _feedbackTimer?.cancel();
    setState(() {
      _inlineFeedbackToken++;
      _inlineFeedbackText = text;
      _inlineFeedbackAccent = accent;
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() {
          _inlineFeedbackText = null;
          _inlineFeedbackAccent = null;
        });
      }
    });
  }

  Future<void> _record(
    PrayerProvider prayer,
    PrayerName prayerName,
    PrayerStatus status,
  ) async {
    if (_busyPrayers.contains(prayerName)) return;
    setState(() => _busyPrayers.add(prayerName));

    try {
      final result = await PrayerSyncCoordinator.recordPrayer(
        context: context,
        prayer: prayerName,
        status: status,
        targetDate: prayer.selectedDate,
      );

      if (!mounted || !result.success) return;

      final p = context.sohba;
      if (result.wasCleared) {
        _showInlineBadge('تم إلغاء التسجيل', p.textSecondary);
      } else if (result.status == PrayerStatus.missed) {
        _showInlineBadge(
          '-${AppConfig.sayyiatPerMissedPrayer} سيئة',
          p.missed,
        );
      } else if (result.hasanatEarned > 0) {
        _showInlineBadge(
          '+${result.hasanatEarned} حسنة',
          result.status.themedColor(p),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyPrayers.remove(prayerName));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final prayer = context.watch<PrayerProvider>();

    final content = RefreshIndicator(
      color: p.isDark ? p.gold : p.emerald,
      backgroundColor: p.sheetSurface,
      onRefresh: () => prayer.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.zero,
        children: [
          _buildHeader(context, prayer),
          const SizedBox(height: 14),
          _buildWeekStrip(context, prayer),
          const SizedBox(height: 16),
          _buildFlowerAndTotal(context, prayer),
          const SizedBox(height: 18),
          if (!prayer.isViewingToday) _buildPastDayBanner(context, prayer),
          _buildPrayerCards(context, prayer),
          const SizedBox(height: 28),
        ],
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: content,
      );
    }

    return GlassScaffold(body: content);
  }

  // ═══════════════════════════════════════════════════════════
  // Header — زمردي ملكي مع اسم اليوم + زر "اليوم" + المجموع
  // ═══════════════════════════════════════════════════════════
  Widget _buildHeader(BuildContext context, PrayerProvider prayer) {
    final p = context.sohba;
    const darkTokens = SohbaPalette.dark;
    final date = prayer.selectedDate;
    final dayName = _arabicDay(date.weekday);
    final dateStr = '${date.day} ${_arabicMonth(date.month)} ${date.year}';
    final total = prayer.selectedDayHasanat;

    return Container(
      margin: widget.embedded
          ? const EdgeInsets.fromLTRB(16, 12, 16, 0)
          : EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        gradient: p.heroHeaderGradient,
        borderRadius: widget.embedded
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(bottom: Radius.circular(28)),
        border: p.isDark
            ? Border.all(color: p.gold.withValues(alpha: 0.28))
            : null,
        boxShadow: [
          BoxShadow(
            color: p.emerald.withValues(alpha: p.isDark ? 0.16 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          if (!widget.embedded) ...[
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.mosque_rounded, color: Colors.white, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'صلاة $dayName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.section.copyWith(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  dateStr,
                  style: AppText.caption.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (!prayer.isViewingToday) ...[
            PressScale(
              onTap: () {
                HapticFeedback.selectionClick();
                prayer.selectToday();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: darkTokens.goldBright.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: darkTokens.goldBright.withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.today_rounded,
                      color: darkTokens.goldBright,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'اليوم',
                      style: AppText.caption.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: darkTokens.goldBright.withValues(alpha: 0.38),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.stars_rounded,
                  color: darkTokens.goldBright,
                  size: 16,
                ),
                const SizedBox(width: 4),
                AnimatedSwitcher(
                  duration: AppMotion.normal,
                  child: Text(
                    '$total / 250',
                    key: ValueKey<int>(total),
                    style: AppText.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // شريط أيام الأسبوع التفاعلي
  // ═══════════════════════════════════════════════════════════
  Widget _buildWeekStrip(BuildContext context, PrayerProvider prayer) {
    final p = context.sohba;
    final days = prayer.displayedWeekDays;
    final activeAccent = p.isDark ? p.gold : p.emerald;
    final weekLabel = _weekRangeLabel(days.first, days.last, prayer);

    return SohbaCard(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      borderRadius: 20,
      child: Column(
        children: [
          // Week navigation header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                _WeekArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'الأسبوع السابق',
                  enabled: true,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    prayer.shiftWeek(-1);
                  },
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          weekLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: p.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (prayer.weekLoading) ...[
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 11,
                          height: 11,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.7,
                            color: activeAccent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _WeekArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'الأسبوع التالي',
                  enabled: prayer.canGoNextWeek,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    prayer.shiftWeek(1);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 7 interactive day tiles
          Row(
            children: days.map((d) {
              final isToday = prayer.isSameAsToday(d);
              final isFuture = prayer.isFutureDate(d);
              final isSelected = _isSameDay(d, prayer.selectedDate);
              final dayStatuses = prayer.statusesForDate(d);

              return Expanded(
                child: _WeekDayTile(
                  dayLetter: _arabicShortDay(d.weekday),
                  dayNumber: d.day,
                  isToday: isToday,
                  isFuture: isFuture,
                  isSelected: isSelected,
                  activeAccent: activeAccent,
                  statuses: dayStatuses,
                  onTap: isFuture
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          prayer.selectDate(d);
                        },
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // الوردة التفاعلية + النقاط + ملخص اليوم
  // ═══════════════════════════════════════════════════════════
  Widget _buildFlowerAndTotal(BuildContext context, PrayerProvider prayer) {
    final p = context.sohba;
    final total = prayer.selectedDayHasanat;
    final recorded = prayer.selectedRecordedCount;
    final isFullDay = recorded == 5;
    final totalColor = isFullDay
        ? p.goldBright
        : (p.isDark ? p.mint : p.emerald);

    return SohbaCard.featured(
      accent: isFullDay ? p.gold : p.emerald,
      showRibbon: isFullDay,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      borderRadius: 24,
      child: Column(
        children: [
          // Top label + inline floating feedback badge
          Row(
            children: [
              Expanded(
                child: Text(
                  prayer.isViewingToday ? 'وردة صلوات اليوم' : 'وردة صلوات اليوم المحدد',
                  style: AppText.subtitle.copyWith(
                    color: p.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: AppMotion.normal,
                switchInCurve: AppMotion.emphasizedCurve,
                switchOutCurve: AppMotion.curve,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: _inlineFeedbackText != null
                    ? Container(
                        key: ValueKey<int>(_inlineFeedbackToken),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (_inlineFeedbackAccent ?? p.gold)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: (_inlineFeedbackAccent ?? p.gold)
                                .withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          _inlineFeedbackText!,
                          style: AppText.label.copyWith(
                            color: _inlineFeedbackAccent ?? p.goldBright,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      )
                    : Container(
                        key: const ValueKey<String>('tap-hint'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: p.subtleFill,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.touch_app_rounded,
                              size: 13,
                              color: p.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'اضغط على أي بتلة',
                              style: AppText.label.copyWith(
                                color: p.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Interactive 60fps centerpiece flower
          Center(
            child: PrayerFlowerWidget(
              statuses: prayer.statuses,
              size: 212,
              interactive: true,
              showLabels: true,
              celebrateOnFull: prayer.isViewingToday && !prayer.loading,
              date: prayer.selectedDate,
              highlightedPrayer: _highlightedPrayer,
              onPetalTap: _onPetalTap,
            ),
          ),
          const SizedBox(height: 8),

          // Divider
          Container(
            height: 1,
            color: p.border.withValues(alpha: 0.65),
          ),
          const SizedBox(height: 12),

          // Animated hasanat counter & motivational line
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prayer.isViewingToday
                        ? 'مجموع حسنات اليوم'
                        : 'مجموع حسنات ذلك اليوم',
                    style: AppText.caption.copyWith(
                      fontSize: 12,
                      color: p.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      AnimatedNumber(
                        value: total,
                        decimals: 0,
                        style: AppText.numberMedium.copyWith(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: totalColor,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ 250',
                        style: AppText.subtitle.copyWith(
                          fontSize: 14.5,
                          color: p.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (isFullDay ? p.gold : p.emerald)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$recorded من 5 صلوات',
                        style: AppText.label.copyWith(
                          color: totalColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _motivational(total, isToday: prayer.isViewingToday),
                      textAlign: TextAlign.end,
                      style: AppText.caption.copyWith(
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPastDayBanner(BuildContext context, PrayerProvider prayer) {
    final p = context.sohba;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Icon(Icons.history_rounded, size: 18, color: p.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'سجل يوم سابق — يمكنك استعراض صلوات هذا اليوم',
                style: AppText.caption.copyWith(
                  color: p.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                prayer.selectToday();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'العودة لليوم',
                style: AppText.caption.copyWith(
                  color: p.isDark ? p.goldBright : p.emerald,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _motivational(int total, {required bool isToday}) {
    if (total >= 250) return 'ما شاء الله! يوم كامل في المسجد';
    if (total >= 150) return 'ما شاء الله، همّة عالية على الخير';
    if (total >= 50) {
      return isToday ? 'بداية طيبة، واصل ثبتك الله' : 'يوم طيب، زادك الله توفيقًا';
    }
    return isToday
        ? 'ابدأ الآن — كل صلاة في المسجد بـ 50 حسنة'
        : 'لا توجد صلوات مسجّلة في هذا اليوم';
  }

  // ═══════════════════════════════════════════════════════════
  // كروت الصلوات الخمس
  // ═══════════════════════════════════════════════════════════
  Widget _buildPrayerCards(BuildContext context, PrayerProvider prayer) {
    final now = DateTime.now();
    final times = AdhanService.timesForDate(prayer.selectedDate);
    final isEditableDay = prayer.isSelectedDateEditable;

    return Column(
      children: [
        for (final prayerName in PrayerName.values)
          KeyedSubtree(
            key: _cardKeys[prayerName],
            child: _buildPrayerCard(
              context: context,
              prayer: prayer,
              prayerName: prayerName,
              status: prayer.statuses[prayerName] ?? PrayerStatus.upcoming,
              adhanTime: times[prayerName]!,
              now: now,
              isEditableDay: isEditableDay,
              isHighlighted: _highlightedPrayer == prayerName,
              isBusy: _busyPrayers.contains(prayerName),
            ),
          ),
      ],
    );
  }

  Widget _buildPrayerCard({
    required BuildContext context,
    required PrayerProvider prayer,
    required PrayerName prayerName,
    required PrayerStatus status,
    required DateTime adhanTime,
    required DateTime now,
    required bool isEditableDay,
    required bool isHighlighted,
    required bool isBusy,
  }) {
    final p = context.sohba;
    final accent = prayerName.themedColor(p);
    final statusColor = status.themedColor(p);
    final canRecordNow = isEditableDay && status.isRecordable;
    final canAdjustRecorded = isEditableDay && status.isRecorded;

    return AnimatedContainer(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: isHighlighted
            ? [
                BoxShadow(
                  color: p.goldBright.withValues(alpha: p.isDark ? 0.34 : 0.28),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: SohbaCard(
        padding: EdgeInsets.zero,
        borderRadius: 18,
        borderColor: isHighlighted
            ? p.goldBright
            : status == PrayerStatus.pending && isEditableDay
                ? p.gold.withValues(alpha: 0.45)
                : null,
        tintColor: isHighlighted
            ? p.gold.withValues(alpha: p.isDark ? 0.12 : 0.08)
            : null,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: accent, width: 4.5),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(prayerName.icon, size: 16, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    prayerName.arabicName,
                    style: AppText.subtitle.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AdhanService.formatTime(adhanTime),
                    style: AppText.caption.copyWith(
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      status.arabicLabel,
                      style: AppText.label.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (canRecordNow)
                Row(
                  children: [
                    _PrayerOptionButton(
                      label: 'مسجد',
                      pts: '+50',
                      active: status == PrayerStatus.mosque,
                      color: p.mosque,
                      enabled: !isBusy,
                      onTap: () =>
                          _record(prayer, prayerName, PrayerStatus.mosque),
                    ),
                    const SizedBox(width: 6),
                    _PrayerOptionButton(
                      label: 'جماعة',
                      pts: '+27',
                      active: status == PrayerStatus.congregation,
                      color: p.congregation,
                      enabled: !isBusy,
                      onTap: () => _record(
                        prayer,
                        prayerName,
                        PrayerStatus.congregation,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _PrayerOptionButton(
                      label: 'منفردًا',
                      pts: '+1',
                      active: status == PrayerStatus.individual,
                      color: p.individual,
                      enabled: !isBusy,
                      onTap: () =>
                          _record(prayer, prayerName, PrayerStatus.individual),
                    ),
                    const SizedBox(width: 6),
                    _PrayerOptionButton(
                      label: 'لم أصلِّ',
                      pts: '0',
                      active: status == PrayerStatus.missed,
                      color: p.missed,
                      enabled: !isBusy,
                      onTap: () =>
                          _record(prayer, prayerName, PrayerStatus.missed),
                    ),
                  ],
                )
              else if (canAdjustRecorded)
                Row(
                  children: [
                    _PrayerOptionButton(
                      label: 'مسجد',
                      pts: '+50',
                      active: status == PrayerStatus.mosque,
                      color: p.mosque,
                      enabled: !isBusy,
                      onTap: () =>
                          _record(prayer, prayerName, PrayerStatus.mosque),
                    ),
                    const SizedBox(width: 6),
                    _PrayerOptionButton(
                      label: 'جماعة',
                      pts: '+27',
                      active: status == PrayerStatus.congregation,
                      color: p.congregation,
                      enabled: !isBusy,
                      onTap: () => _record(
                        prayer,
                        prayerName,
                        PrayerStatus.congregation,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _PrayerOptionButton(
                      label: 'منفردًا',
                      pts: '+1',
                      active: status == PrayerStatus.individual,
                      color: p.individual,
                      enabled: !isBusy,
                      onTap: () =>
                          _record(prayer, prayerName, PrayerStatus.individual),
                    ),
                  ],
                )
              else
                _buildReadOnlyStatusRow(
                  context: context,
                  status: status,
                  statusColor: statusColor,
                  adhanTime: adhanTime,
                  now: now,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyStatusRow({
    required BuildContext context,
    required PrayerStatus status,
    required Color statusColor,
    required DateTime adhanTime,
    required DateTime now,
  }) {
    final p = context.sohba;

    if (status.isRecorded) {
      final (icon, desc) = switch (status) {
        PrayerStatus.mosque => (Icons.mosque_rounded, 'أُدّيت في المسجد'),
        PrayerStatus.congregation => (Icons.groups_rounded, 'أُدّيت جماعة'),
        _ => (Icons.person_rounded, 'أُدّيت منفردًا'),
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: p.isDark ? 0.14 : 0.09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: statusColor.withValues(alpha: 0.30)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: statusColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                desc,
                style: AppText.caption.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            Text(
              '+${status.hasanat} حسنة',
              style: AppText.caption.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      );
    }

    if (status == PrayerStatus.qada) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: p.qada.withValues(alpha: p.isDark ? 0.14 : 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.qada.withValues(alpha: 0.32)),
        ),
        child: Row(
          children: [
            Icon(Icons.task_alt_rounded, size: 18, color: p.qada),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'أُدّيت قضاءً — مُحيت السيئات بالتوبة',
                style: AppText.caption.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.qada,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (status == PrayerStatus.missed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: p.missed.withValues(alpha: p.isDark ? 0.12 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.missed.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, size: 18, color: p.missed),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'فاتت — ${AppConfig.sayyiatPerMissedPrayer} سيئة',
                style: AppText.caption.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.missed,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final diff = adhanTime.difference(now);
    final remaining = diff.isNegative
        ? 'لم يأذّن بعد'
        : diff.inHours > 0
            ? 'لم يأذّن بعد • متبقٍ ${diff.inHours} س ${diff.inMinutes % 60} د'
            : 'لم يأذّن بعد • متبقٍ ${diff.inMinutes} دقيقة';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, size: 17, color: statusColor),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              remaining,
              style: AppText.caption.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _weekRangeLabel(DateTime first, DateTime last, PrayerProvider prayer) {
    if (!prayer.canGoNextWeek) return 'هذا الأسبوع';
    if (first.month == last.month) {
      return '${first.day} – ${last.day} ${_arabicMonth(first.month)}';
    }
    return '${first.day} ${_arabicMonth(first.month)} – ${last.day} ${_arabicMonth(last.month)}';
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _arabicDay(int weekday) {
    const names = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return names[weekday - 1];
  }

  String _arabicShortDay(int weekday) {
    const names = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    return names[weekday - 1];
  }

  String _arabicMonth(int m) {
    const names = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return names[m - 1];
  }
}

class _WeekArrowButton extends StatelessWidget {
  const _WeekArrowButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return IconButton(
      tooltip: tooltip,
      onPressed: enabled ? onTap : null,
      icon: Icon(
        icon,
        size: 20,
        color: enabled ? p.textPrimary : p.textSecondary.withValues(alpha: 0.3),
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 30),
    );
  }
}

class _WeekDayTile extends StatelessWidget {
  const _WeekDayTile({
    required this.dayLetter,
    required this.dayNumber,
    required this.isToday,
    required this.isFuture,
    required this.isSelected,
    required this.activeAccent,
    required this.statuses,
    required this.onTap,
  });

  final String dayLetter;
  final int dayNumber;
  final bool isToday;
  final bool isFuture;
  final bool isSelected;
  final Color activeAccent;
  final Map<PrayerName, PrayerStatus> statuses;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

    return Opacity(
      opacity: isFuture ? 0.36 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dayLetter,
                style: AppText.label.copyWith(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? activeAccent
                      : isToday
                          ? p.textPrimary
                          : p.textSecondary,
                ),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? activeAccent
                      : isToday
                          ? activeAccent.withValues(alpha: 0.14)
                          : Colors.transparent,
                  border: !isSelected && isToday
                      ? Border.all(
                          color: activeAccent.withValues(alpha: 0.65),
                          width: 1.3,
                        )
                      : null,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: activeAccent.withValues(
                              alpha: p.isDark ? 0.32 : 0.24,
                            ),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$dayNumber',
                  style: AppText.caption.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? p.textOnAccent : p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // 5 mini status dots representing Fajr .. Isha
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < PrayerName.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    _dot(p, statuses[PrayerName.values[i]], isFuture),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(SohbaPalette p, PrayerStatus? status, bool future) {
    final Color color;
    if (future || status == null) {
      color = p.border.withValues(alpha: 0.55);
    } else if (status.isRecorded) {
      color = status.themedColor(p);
    } else if (status == PrayerStatus.qada) {
      color = p.qada;
    } else if (status == PrayerStatus.missed) {
      color = p.missed.withValues(alpha: 0.68);
    } else {
      color = p.border;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      width: 4.2,
      height: 4.2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}

class _PrayerOptionButton extends StatelessWidget {
  const _PrayerOptionButton({
    required this.label,
    required this.pts,
    required this.active,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String pts;
  final bool active;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final inactiveBg = p.surfaceElevated;

    return Expanded(
      child: PressScale(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
          decoration: BoxDecoration(
            color: active ? color : inactiveBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: active ? color : color.withValues(alpha: 0.35),
              width: active ? 1.4 : 1.0,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: p.isDark ? 0.30 : 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (active) ...[
                    Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: p.textOnAccent,
                    ),
                    const SizedBox(width: 2),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: active ? p.textOnAccent : p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                pts,
                style: AppText.label.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? p.textOnAccent.withValues(alpha: 0.90)
                      : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
