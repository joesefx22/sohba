import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/features/prayer/prayer_log.dart';

/// Respectful, theme-aware confirmation Bottom Sheet shown before recording
/// [PrayerStatus.missed] («لم أصلِّ») so users never trigger it accidentally.
class MissedPrayerConfirmSheet extends StatelessWidget {
  const MissedPrayerConfirmSheet({
    super.key,
    required this.prayer,
  });

  final PrayerName prayer;

  /// Presents the sheet and returns `true` only if the user explicitly confirms.
  static Future<bool> show(
    BuildContext context, {
    required PrayerName prayer,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MissedPrayerConfirmSheet(prayer: prayer),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: p.sheetSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: p.missed.withValues(alpha: 0.35)),
          left: BorderSide(color: p.border),
          right: BorderSide(color: p.border),
        ),
        boxShadow: [
          BoxShadow(
            color: p.cardShadow,
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(22, 12, 22, 22 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: p.border,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 18),

          // Emblem
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.missed.withValues(alpha: p.isDark ? 0.16 : 0.12),
              border: Border.all(
                color: p.missed.withValues(alpha: 0.45),
                width: 1.5,
              ),
            ),
            child: Icon(
              Icons.warning_amber_rounded,
              color: p.missed,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),

          // Title
          Text(
            'تأكيد تسجيل صلاة ${prayer.arabicName} كفائتة',
            textAlign: TextAlign.center,
            style: AppText.section.copyWith(
              color: p.textPrimary,
              fontSize: 18.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),

          // Gentle spiritual reminder
          Text(
            'إن كان وقتها لم ينتهِ بعد، يمكنك المبادرة لأدائها الآن وتسجيلها بكل يُسر.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(
              color: p.textSecondary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),

          // Consequence breakdown card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.missed.withValues(alpha: 0.28)),
            ),
            child: Column(
              children: [
                _ImpactRow(
                  icon: Icons.remove_circle_outline_rounded,
                  iconColor: p.missed,
                  text:
                      'سيتم تسجيل ${AppConfig.sayyiatPerMissedPrayer} سيئة لفوات هذه الصلاة.',
                ),
                const SizedBox(height: 10),
                _ImpactRow(
                  icon: Icons.local_fire_department_outlined,
                  iconColor: p.warning,
                  text: 'قد يؤثر ذلك على سلسلة التزامك اليومية وإنجازات الأسبوع.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Clear Cancel & Confirm buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.border),
                    backgroundColor: p.surfaceElevated,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'إلغاء',
                    style: AppText.button.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(context).pop(true);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.missed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'تأكيد',
                    style: AppText.button.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactRow extends StatelessWidget {
  const _ImpactRow({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppText.caption.copyWith(
              color: p.textPrimary,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
