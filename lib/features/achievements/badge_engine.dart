import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:sohba/features/prayer/prayer_log.dart';
import 'badge.dart';

/// Unified badge progress & eligibility engine covering both simple threshold
/// missions and multi-requirement compound missions.
class BadgeEngine {
  BadgeEngine._();

  // ═══════════════════════════════════════════════════════════
  // 1. REAL PROGRESS CALCULATION (Simple + Compound)
  // ═══════════════════════════════════════════════════════════

  /// Computes accurate real-time [BadgeProgress] for [badge] using [ctx].
  static BadgeProgress progressFor(
    Badge badge,
    BadgeContext ctx, {
    bool isUnlocked = false,
  }) {
    if (badge.isCompound) {
      return _compoundProgress(badge, ctx, isUnlocked: isUnlocked);
    }

    final target = math.max(1, badge.targetValue ?? 1);
    final rawCurrent = ctx.valueFor(badge.condition);
    final current = isUnlocked ? target : rawCurrent.clamp(0, target);
    final ratio = (current / target).clamp(0.0, 1.0);

    return BadgeProgress(
      current: current,
      target: target,
      ratio: ratio,
      progressLabel: formatProgressLabel(badge.condition, current, target),
    );
  }

  /// Whether [badge]'s mission criteria are currently satisfied by [ctx].
  static bool isSatisfied(Badge badge, BadgeContext ctx) =>
      progressFor(badge, ctx).isMet;

  static BadgeProgress _compoundProgress(
    Badge badge,
    BadgeContext ctx, {
    required bool isUnlocked,
  }) {
    final req = badge.requirements ?? const <String, dynamic>{};

    // Case A: min_sunnah_rakat
    final minSunnah = (req['min_sunnah_rakat'] as num?)?.toInt();
    if (minSunnah != null && minSunnah > 0) {
      final current =
          isUnlocked ? minSunnah : ctx.bestDailySunnahRakat.clamp(0, minSunnah);
      final completed = isUnlocked || current >= minSunnah;
      return BadgeProgress(
        current: current,
        target: minSunnah,
        ratio: (current / minSunnah).clamp(0.0, 1.0),
        progressLabel: '$current / $minSunnah ركعة',
        requirements: [
          MissionRequirementProgress(
            key: 'min_sunnah_rakat',
            labelAr: 'إتمام $minSunnah ركعة سنة في يوم واحد',
            current: current,
            target: minSunnah,
            completed: completed,
          ),
        ],
      );
    }

    // Case B: has_duha
    if (req['has_duha'] == true) {
      final completed = isUnlocked || ctx.hasDuhaRecent;
      final current = completed ? 1 : 0;
      return BadgeProgress(
        current: current,
        target: 1,
        ratio: completed ? 1.0 : 0.0,
        progressLabel: completed ? '1 / 1 صلاة' : '0 / 1 صلاة',
        requirements: [
          MissionRequirementProgress(
            key: 'has_duha',
            labelAr: 'أداء صلاة الضحى',
            current: current,
            target: 1,
            completed: completed,
          ),
        ],
      );
    }

    // Case C: all_of — all flags satisfied on the SAME day within the window
    final rawAllOf = req['all_of'];
    if (rawAllOf is List && rawAllOf.isNotEmpty) {
      final flags = rawAllOf.map((e) => e.toString()).toList();
      final bestDayFlags = _bestMatchingDayFlags(ctx.recentDayFacts, flags);

      final items = <MissionRequirementProgress>[];
      var completedCount = 0;

      for (final flag in flags) {
        final done = isUnlocked || bestDayFlags.contains(flag);
        if (done) completedCount++;
        items.add(
          MissionRequirementProgress(
            key: flag,
            labelAr: labelForRequirementFlag(flag),
            current: done ? 1 : 0,
            target: 1,
            completed: done,
          ),
        );
      }

      final target = flags.length;
      final ratio = target == 0 ? 0.0 : (completedCount / target).clamp(0.0, 1.0);
      return BadgeProgress(
        current: completedCount,
        target: target,
        ratio: ratio,
        progressLabel: '$completedCount / $target شروط',
        requirements: items,
      );
    }

    // Case D: generic multi-metric compound map (e.g. {"fajr_mosque_days": 3})
    final items = <MissionRequirementProgress>[];
    var completedCount = 0;
    var ratioSum = 0.0;

    for (final entry in req.entries) {
      final value = entry.value;
      if (value is num) {
        final t = math.max(1, value.toInt());
        final c = isUnlocked ? t : ctx.valueFor(entry.key).clamp(0, t);
        final done = isUnlocked || c >= t;
        if (done) completedCount++;
        ratioSum += (c / t).clamp(0.0, 1.0);
        items.add(
          MissionRequirementProgress(
            key: entry.key,
            labelAr: labelForRequirementFlag(entry.key),
            current: c,
            target: t,
            completed: done,
          ),
        );
      } else if (value is bool && value) {
        final c = isUnlocked ? 1 : ctx.valueFor(entry.key).clamp(0, 1);
        final done = isUnlocked || c >= 1;
        if (done) completedCount++;
        ratioSum += done ? 1.0 : 0.0;
        items.add(
          MissionRequirementProgress(
            key: entry.key,
            labelAr: labelForRequirementFlag(entry.key),
            current: c,
            target: 1,
            completed: done,
          ),
        );
      }
    }

    final total = math.max(1, items.length);
    final ratio = items.isEmpty ? 0.0 : (ratioSum / total).clamp(0.0, 1.0);
    return BadgeProgress(
      current: completedCount,
      target: items.isEmpty ? 1 : items.length,
      ratio: ratio,
      progressLabel: '$completedCount / $total شروط',
      requirements: items,
    );
  }

  /// Picks the day in [recentDayFacts] that satisfies the highest number of
  /// [requiredFlags] (breaking ties in favor of the most recent date).
  static Set<String> _bestMatchingDayFlags(
    Map<String, List<String>> recentDayFacts,
    List<String> requiredFlags,
  ) {
    if (recentDayFacts.isEmpty) return const {};

    final sortedKeys = recentDayFacts.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    Set<String> bestSet = const {};
    var bestCount = -1;

    for (final dayKey in sortedKeys) {
      final daySet = recentDayFacts[dayKey]!.toSet();
      var count = 0;
      for (final flag in requiredFlags) {
        if (daySet.contains(flag)) count++;
      }
      if (count > bestCount) {
        bestCount = count;
        bestSet = daySet;
        if (bestCount == requiredFlags.length) break;
      }
    }
    return bestSet;
  }

  // ═══════════════════════════════════════════════════════════
  // 2. LOCAL / OFFLINE CONTEXT FALLBACK COMPUTATION
  // ═══════════════════════════════════════════════════════════

  /// Computes a complete [BadgeContext] locally from cached [prayerLogs],
  /// optional [qiyamLogsByDate], profile totals, and habit streaks.
  ///
  /// Used as a seamless offline fallback or if migration 027 RPC is not yet
  /// available on the backend.
  static BadgeContext compute({
    required List<PrayerLog> prayerLogs,
    Map<String, Map<String, dynamic>> qiyamLogsByDate = const {},
    int? profileTotalHasanat,
    int? fallbackOverallStreak,
    int? fallbackLongestStreak,
    Map<String, int> habitStreaks = const {},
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

    // ── Streaks ──────────────────────────────────────────────
    final fajrStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      _isJamaahOrMosque,
      prayer: PrayerName.fajr,
      byDate: byDate,
    );

    final allPrayersStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      _isRecorded,
      requireAllPrayers: true,
      byDate: byDate,
    );

    final computedOverallStreak = _consecutiveStreak(
      sortedDays,
      todayDate,
      _isRecorded,
      byDate: byDate,
    );
    final overallStreak = math.max(
      computedOverallStreak,
      fallbackOverallStreak ?? 0,
    );
    final longestStreak = math.max(
      overallStreak,
      fallbackLongestStreak ?? 0,
    );

    // Qiyam streak computed from actual qiyam_logs + habit_streaks['qiyam']
    final qiyamDates = <DateTime>{};
    for (final entry in qiyamLogsByDate.entries) {
      final d = _parseKey(entry.key);
      if (d == null) continue;
      final row = entry.value;
      final hasNightWorship = row['witr'] == true ||
          row['shaf'] == true ||
          row['qiyam_prayed'] == true ||
          ((row['tahajjud_rakat'] as num?)?.toInt() ?? 0) > 0;
      if (hasNightWorship) qiyamDates.add(d);
    }
    final qiyamStreak = math.max(
      _consecutiveDateSetStreak(qiyamDates, todayDate),
      habitStreaks['qiyam'] ?? 0,
    );

    final athkarStreak = [
      habitStreaks['morning_athkar'] ?? 0,
      habitStreaks['evening_athkar'] ?? 0,
      habitStreaks['after_prayer_athkar'] ?? 0,
    ].fold<int>(0, math.max);

    final prayerHasanatSum =
        prayerLogs.fold<int>(0, (sum, log) => sum + log.hasanat);
    final totalHasanat = math.max(prayerHasanatSum, profileTotalHasanat ?? 0);

    // ── Rolling 7-day & 30-day windows ───────────────────────
    final weekStart = todayDate.subtract(const Duration(days: 6));
    final monthStart = todayDate.subtract(const Duration(days: 29));

    var weeklyPrayersCount = 0;
    var weeklyJamaahCount = 0;
    var weeklyMosqueCount = 0;
    var weeklyHasanat = 0;
    var monthlyJamaahCount = 0;

    final fajrMosqueDaysSet = <DateTime>{};
    final factsByDay = <String, Set<String>>{};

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

        final dayKey = _dayKey(logDay);
        final set = factsByDay.putIfAbsent(dayKey, () => <String>{});
        if (log.status == PrayerStatus.mosque) {
          set.add('${log.prayer.name}_mosque');
          set.add('${log.prayer.name}_congregation');
        } else if (log.status == PrayerStatus.congregation) {
          set.add('${log.prayer.name}_congregation');
        } else if (log.status == PrayerStatus.individual) {
          set.add('${log.prayer.name}_individual');
        }
      }

      if (isWithinMonth && _isJamaahOrMosque(log)) {
        monthlyJamaahCount++;
      }
    }

    // ── Qiyam / Sunnah / Duha stats (last 7 days) ────────────
    var bestDailySunnahRakat = 0;
    var hasDuhaRecent = false;
    final duhaDays = <DateTime>{};

    for (final entry in qiyamLogsByDate.entries) {
      final d = _parseKey(entry.key);
      if (d == null || d.isBefore(weekStart) || d.isAfter(todayDate)) continue;
      final row = entry.value;

      final sunnah = (row['sunnah_rakat'] as num?)?.toInt() ?? 0;
      if (sunnah > bestDailySunnahRakat) bestDailySunnahRakat = sunnah;

      final set = factsByDay.putIfAbsent(entry.key, () => <String>{});
      if (row['witr'] == true) set.add('witr');
      if (row['shaf'] == true) set.add('shaf');
      if (row['duha'] == true) {
        set.add('duha');
        hasDuhaRecent = true;
        duhaDays.add(d);
      }
      if (row['qiyam_prayed'] == true ||
          ((row['tahajjud_rakat'] as num?)?.toInt() ?? 0) > 0) {
        set.add('qiyam');
      }
      if (row['dua_done'] == true ||
          ((row['dua_count'] as num?)?.toInt() ?? 0) > 0) {
        set.add('dua');
      }
    }

    final recentDayFacts = <String, List<String>>{
      for (final e in factsByDay.entries) e.key: (e.value.toList()..sort()),
    };

    return BadgeContext(
      fajrCongregationStreak: fajrStreak,
      allPrayersOnTimeDays: allPrayersStreak,
      qiyamStreak: qiyamStreak,
      athkarStreak: athkarStreak,
      overallStreak: overallStreak,
      longestStreak: longestStreak,
      totalHasanat: totalHasanat,
      weeklyPrayersCount: weeklyPrayersCount,
      fajrMosqueDays: fajrMosqueDaysSet.length,
      weeklyJamaahCount: weeklyJamaahCount,
      weeklyMosqueCount: weeklyMosqueCount,
      weeklyHasanat: weeklyHasanat,
      monthlyJamaahCount: monthlyJamaahCount,
      bestDailySunnahRakat: bestDailySunnahRakat,
      hasDuhaRecent: hasDuhaRecent,
      duhaDaysWeek: duhaDays.length,
      recentDayFacts: recentDayFacts,
      computedAt: DateTime.now(),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // 3. LOCALIZED LABELS
  // ═══════════════════════════════════════════════════════════

  static String formatProgressLabel(String condition, int current, int target) {
    switch (condition) {
      case 'fajr_congregation_streak':
      case 'all_prayers_on_time':
      case 'overall_streak':
      case 'longest_streak':
      case 'athkar_streak':
      case 'fajr_mosque_days':
      case 'duha_days_week':
        return '$current / $target يوم';
      case 'qiyam_streak':
        return '$current / $target ليلة';
      case 'weekly_prayers_count':
      case 'weekly_mosque_count':
      case 'weekly_jamaah_count':
      case 'monthly_jamaah_count':
        return '$current / $target صلاة';
      case 'weekly_hasanat':
      case 'total_hasanat':
        return '$current / $target حسنة';
      case 'min_sunnah_rakat':
      case 'best_daily_sunnah_rakat':
        return '$current / $target ركعة';
      default:
        return '$current / $target';
    }
  }

  static String labelForRequirementFlag(String flag) {
    const map = <String, String>{
      'fajr_mosque': 'صلاة الفجر في المسجد',
      'dhuhr_mosque': 'صلاة الظهر في المسجد',
      'asr_mosque': 'صلاة العصر في المسجد',
      'maghrib_mosque': 'صلاة المغرب في المسجد',
      'isha_mosque': 'صلاة العشاء في المسجد',
      'fajr_congregation': 'صلاة الفجر جماعة أو في المسجد',
      'dhuhr_congregation': 'صلاة الظهر جماعة أو في المسجد',
      'asr_congregation': 'صلاة العصر جماعة أو في المسجد',
      'maghrib_congregation': 'صلاة المغرب جماعة أو في المسجد',
      'isha_congregation': 'صلاة العشاء جماعة أو في المسجد',
      'fajr_individual': 'صلاة الفجر في وقتها',
      'dhuhr_individual': 'صلاة الظهر في وقتها',
      'asr_individual': 'صلاة العصر في وقتها',
      'maghrib_individual': 'صلاة المغرب في وقتها',
      'isha_individual': 'صلاة العشاء في وقتها',
      'shaf': 'صلاة الشفع',
      'witr': 'صلاة الوتر',
      'duha': 'صلاة الضحى',
      'has_duha': 'صلاة الضحى',
      'qiyam': 'قيام الليل',
      'dua': 'الدعاء في قيام الليل',
      'min_sunnah_rakat': 'ركعات السنن الرواتب',
    };
    return map[flag] ?? flag;
  }

  // ═══════════════════════════════════════════════════════════
  // 4. INTERNAL HELPERS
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
    final start = byDate.containsKey(today)
        ? today
        : (byDate.containsKey(yesterday) ? yesterday : null);
    if (start == null) return 0;

    var streak = 0;
    var cursor = start;

    while (streak < 400) {
      final dayMap = byDate[cursor];
      if (dayMap == null) break;

      final bool dayQualifies;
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
    }

    return streak;
  }

  static int _consecutiveDateSetStreak(Set<DateTime> dates, DateTime today) {
    if (dates.isEmpty) return 0;
    final yesterday = today.subtract(const Duration(days: 1));
    var cursor = dates.contains(today)
        ? today
        : (dates.contains(yesterday) ? yesterday : null);
    if (cursor == null) return 0;

    var streak = 0;
    while (cursor != null && dates.contains(cursor) && streak < 400) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parseKey(String key) {
    try {
      final parts = key.split('-');
      if (parts.length != 3) return null;
      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    } catch (_) {
      return null;
    }
  }

  static void debugLogContext(BadgeContext ctx) {
    debugPrint('BadgeContext:');
    debugPrint('  fajr_congregation_streak: ${ctx.fajrCongregationStreak}');
    debugPrint('  all_prayers_on_time:      ${ctx.allPrayersOnTimeDays}');
    debugPrint('  qiyam_streak:             ${ctx.qiyamStreak}');
    debugPrint('  athkar_streak:            ${ctx.athkarStreak}');
    debugPrint('  overall_streak:           ${ctx.overallStreak}');
    debugPrint('  total_hasanat:            ${ctx.totalHasanat}');
    debugPrint('  weekly_prayers_count:     ${ctx.weeklyPrayersCount}');
    debugPrint('  fajr_mosque_days:         ${ctx.fajrMosqueDays}');
    debugPrint('  weekly_jamaah_count:      ${ctx.weeklyJamaahCount}');
    debugPrint('  weekly_mosque_count:      ${ctx.weeklyMosqueCount}');
    debugPrint('  weekly_hasanat:           ${ctx.weeklyHasanat}');
    debugPrint('  monthly_jamaah_count:     ${ctx.monthlyJamaahCount}');
    debugPrint('  best_daily_sunnah_rakat:  ${ctx.bestDailySunnahRakat}');
    debugPrint('  has_duha_recent:          ${ctx.hasDuhaRecent}');
    debugPrint('  recent_day_facts days:    ${ctx.recentDayFacts.length}');
  }
}
