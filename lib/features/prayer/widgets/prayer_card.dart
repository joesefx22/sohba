import 'dart:async';
import 'package:flutter/material.dart';

import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/features/prayer/prayer_engine.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'prayer_status_chip.dart';
import 'package:sohba/core/widgets/press_scale.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

String _fmt(Duration d) {
  if (d.isNegative) return 'الآن';
  if (d.inHours > 0) return '${d.inHours}س ${d.inMinutes % 60}د';
  return '${d.inMinutes}د';
}

/// Short, live hint for the current phase.
String prayerPhaseHint(PrayerPhase phase, PrayerTimeline tl, DateTime now) {
  switch (phase) {
    case PrayerPhase.beforeAdhan:
      return 'يتبقى ${_fmt(tl.adhan.difference(now))} للأذان';
    case PrayerPhase.waitingForCongregation:
      return 'الجماعة بعد ${_fmt(tl.congregationOpen.difference(now))}';
    case PrayerPhase.congregationOpen:
      return 'وقت الجماعة — ${_fmt(tl.congregationClose.difference(now))}';
    case PrayerPhase.individualOpen:
      return 'وقت الانفراد — ${_fmt(tl.individualClose.difference(now))}';
    case PrayerPhase.qadaOpen:
      return 'وقت القضاء — ${_fmt(tl.qadaClose.difference(now))}';
    case PrayerPhase.missed:
      return 'فاتت الصلاة — يمكنك التوبة والقضاء';
  }
}

/// One prayer row or featured hero card.
class PrayerCard extends StatelessWidget {
  final PrayerName prayer;
  final PrayerLog log;
  final PrayerTimeline timeline;
  final VoidCallback onTap;
  final bool isCurrent;

  const PrayerCard({
    super.key,
    required this.prayer,
    required this.log,
    required this.timeline,
    required this.onTap,
    this.isCurrent = false,
  });

  @override
  Widget build(BuildContext context) =>
      isCurrent ? _hero(context) : _compact(context);

  Widget _compact(BuildContext context) {
    final p = context.sohba;
    final phase = timeline.phaseAt(DateTime.now());
    final statusColor = log.status.themedColor(p);

    return SohbaCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              prayer.icon,
              size: 22,
              color: log.status == PrayerStatus.pending
                  ? p.textSecondary
                  : statusColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prayer.arabicName,
                  style: AppText.section.copyWith(
                    fontSize: 16,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AdhanService.formatTime(timeline.adhan),
                  style: AppText.caption.copyWith(
                    fontSize: 13,
                    color: p.textSecondary,
                  ),
                ),
                if (phase == PrayerPhase.congregationOpen &&
                    !log.isRecorded) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: p.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'وقت الجماعة مفتوح',
                        style: AppText.caption.copyWith(
                          color: p.isDark ? p.mint : p.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          PrayerStatusChip(status: log.status),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final p = context.sohba;
    final phase = timeline.phaseAt(DateTime.now());
    final label =
        phase == PrayerPhase.beforeAdhan ? 'الصلاة القادمة' : 'الصلاة الآن';
    final highlightColor = p.isDark ? p.mint : p.emerald;

    return SohbaCard.featured(
      accent: p.emerald,
      borderRadius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(20),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: p.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(prayer.icon, size: 32, color: highlightColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppText.caption.copyWith(
                        color: highlightColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      prayer.arabicName,
                      style: AppText.heading.copyWith(
                        fontSize: 26,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              PrayerStatusChip(status: log.status),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AdhanService.formatTime(timeline.adhan),
                style: AppText.number.copyWith(
                  fontSize: 34,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              Flexible(child: _LivePhaseHint(timeline: timeline)),
            ],
          ),
          const SizedBox(height: 18),
          if (!log.isRecorded)
            PressScale(
              onTap: onTap,
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: p.primaryGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'سجّل صلاتك',
                  style: AppText.section.copyWith(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                Icon(Icons.check_circle_outline,
                    size: 20, color: highlightColor),
                const SizedBox(width: 8),
                Text(
                  'تم تسجيل الصلاة',
                  style: AppText.body.copyWith(color: highlightColor),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LivePhaseHint extends StatefulWidget {
  const _LivePhaseHint({required this.timeline});
  final PrayerTimeline timeline;

  @override
  State<_LivePhaseHint> createState() => _LivePhaseHintState();
}

class _LivePhaseHintState extends State<_LivePhaseHint> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final now = DateTime.now();
    return Text(
      prayerPhaseHint(widget.timeline.phaseAt(now), widget.timeline, now),
      textAlign: TextAlign.end,
      style: AppText.caption.copyWith(
        fontSize: 13,
        color: p.textSecondary,
      ),
    );
  }
}
