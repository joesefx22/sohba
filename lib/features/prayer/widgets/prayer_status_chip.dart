import 'package:flutter/material.dart';

import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/core/theme/app_theme.dart';

class PrayerStatusChip extends StatelessWidget {
  final PrayerStatus status;
  const PrayerStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final c = status.themedColor(p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Text(
        status.arabicLabel,
        style: AppText.caption.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: c,
        ),
      ),
    );
  }
}
