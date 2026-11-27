import 'package:flutter/foundation.dart';

import '../models/badge.dart';
import '../models/prayer_log.dart';

/// Computes all metrics that badges depend on.
class BadgeEngine {
  BadgeEngine._();

  static BadgeContext compute({
    required List<PrayerLog> prayerLogs,
  }) {
    final byDate = <DateTime, Map<PrayerName, PrayerLog>>{};
    for (final log in prayerLogs) {
      final day = DateTime(log.date.year, log.date.month, log.date.day);
      byDate.putIfAbsent(day, () => {});
      byDate[day]![log.prayer] = log;
    }

    final sortedDays = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    // ═════════════════════════════════════════════════════════
    // LEGACY STREAKS
    // ═════════════════════════════════════════════════════════
    final fajrStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      (log) => _isJamaahOrMosque(log),
      prayer: PrayerName.fajr,
      byDate: byDate,
    );

    final allPrayersStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      (log) => _isRecorded(log),
      requireAllPrayers: true,
      byDate: byDate,
    );

    final qiyamStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      (log) => _isJamaahOrMosque(log),
      prayer: PrayerName.isha,
      byDate: byDate,
    );

    const athkarStreak = 0;

    final overallStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      (log) =>
          log.status != PrayerStatus.pending &&
          log.status != PrayerStatus.missed,
      byDate: byDate,
    );

    final totalHasanat =
        prayerLogs.fold<int>(0, (sum, log) => sum + log.hasanat);

    // ═════════════════════════════════════════════════════════
    // NEW — Weekly / Monthly windows
    // ═════════════════════════════════════════════════════════
    final weekStart = todayDate.subtract(const Duration(days: 6));
    final monthStart = todayDate.subtract(const Duration(days: 29));

    int weeklyPrayersCount = 0; // weekly_prayers_count
    int weeklyJamaahCount = 0;  // weekly_jamaah_count
    int weeklyMosqueCount = 0;  // weekly_mosque_count
    int weeklyHasanat = 0;      // weekly_hasanat
    int monthlyJamaahCount = 0; // monthly_jamaah_count

    final fajrMosqueDaysSet = <DateTime>{};

    for (final log in prayerLogs) {
      final logDay = DateTime(log.date.year, log.date.month, log.date.day);
      final isWithinWeek =
          !logDay.isBefore(weekStart) && !logDay.isAfter(todayDate);
      final isWithinMonth =
          !logDay.isBefore(monthStart) && !logDay.isAfter(todayDate);

      if (isWithinWeek) {
        if (_isRecorded(log)) weeklyPrayersCount++;
        if (_isJamaahOrMosque(log)) weeklyJamaahCount++;
        if (log.status == PrayerStatus.mosque) weeklyMosqueCount++;
        weeklyHasanat += log.hasanat;

        if (log.prayer == PrayerName.fajr &&
            log.status == PrayerStatus.mosque) {
          fajrMosqueDaysSet.add(logDay);
        }
      }

      if (isWithinMonth && _isJamaahOrMosque(log)) {
        monthlyJamaahCount++;
      }
    }

    final fajrMosqueDays = fajrMosqueDaysSet.length;

    return BadgeContext(
      // Legacy
      fajrCongregationStreak: fajrStreak,
      allPrayersOnTimeDays: allPrayersStreak,
      qiyamStreak: qiyamStreak,
      athkarStreak: athkarStreak,
      overallStreak: overallStreak,
      totalHasanat: totalHasanat,
      // New
      weeklyPrayersCount: weeklyPrayersCount,
      fajrMosqueDays: fajrMosqueDays,
      weeklyJamaahCount: weeklyJamaahCount,
      weeklyMosqueCount: weeklyMosqueCount,
      weeklyHasanat: weeklyHasanat,
      monthlyJamaahCount: monthlyJamaahCount,
    );
  }

  // ═══════════════════════════════════════════════════════════
  // Helpers
  // ═══════════════════════════════════════════════════════════
  static bool _isRecorded(PrayerLog log) =>
      log.status == PrayerStatus.mosque ||
      log.status == PrayerStatus.congregation ||
      log.status == PrayerStatus.individual;

  static bool _isJamaahOrMosque(PrayerLog log) =>
      log.status == PrayerStatus.mosque ||
      log.status == PrayerStatus.congregation;

  static int _consecutiveStreak(
    List<DateTime> sortedDays,
    DateTime today,
    bool Function(PrayerLog) predicate, {
    PrayerName? prayer,
    bool requireAllPrayers = false,
    required Map<DateTime, Map<PrayerName, PrayerLog>> byDate,
  }) {
    if (sortedDays.isEmpty) return 0;

    final yesterday = today.subtract(const Duration(days: 1));
    final start = sortedDays.first == today ? today : yesterday;

    int streak = 0;
    DateTime cursor = start;

    for (int i = 0; i < sortedDays.length; i++) {
      final dayMap = byDate[cursor];
      if (dayMap == null) break;

      bool dayQualifies;
      if (requireAllPrayers) {
        dayQualifies = PrayerName.values.every((p) {
          final log = dayMap[p];
          return log != null && predicate(log);
        });
      } else if (prayer != null) {
        final log = dayMap[prayer];
        dayQualifies = log != null && predicate(log);
      } else {
        dayQualifies = dayMap.values.any(predicate);
      }

      if (!dayQualifies) break;

      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
      if (streak > 400) break;
    }

    return streak;
  }

  static void debugLogContext(BadgeContext ctx) {
    debugPrint('BadgeContext:');
    debugPrint('  fajr_congregation_streak: ${ctx.fajrCongregationStreak}');
    debugPrint('  all_prayers_on_time:      ${ctx.allPrayersOnTimeDays}');
    debugPrint('  qiyam_streak:             ${ctx.qiyamStreak}');
    debugPrint('  overall_streak:           ${ctx.overallStreak}');
    debugPrint('  total_hasanat:            ${ctx.totalHasanat}');
    debugPrint('  weekly_prayers_count:     ${ctx.weeklyPrayersCount}');
    debugPrint('  fajr_mosque_days:         ${ctx.fajrMosqueDays}');
    debugPrint('  weekly_jamaah_count:      ${ctx.weeklyJamaahCount}');
    debugPrint('  weekly_mosque_count:      ${ctx.weeklyMosqueCount}');
    debugPrint('  weekly_hasanat:           ${ctx.weeklyHasanat}');
    debugPrint('  monthly_jamaah_count:     ${ctx.monthlyJamaahCount}');
  }
}