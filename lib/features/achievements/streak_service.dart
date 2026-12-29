import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/features/prayer/prayer_log.dart';

/// Focused streak calculations & bonus multipliers.
///
/// Sohba tracks exactly two focused streaks:
/// 1) All 5 daily prayers streak (consecutive days completing all 5 prayers on time)
/// 2) Fajr streak (consecutive days praying Fajr on time: mosque/congregation/individual)
class StreakService {
  StreakService._();

  static List<int> get milestones => AppConfig.streakMilestones;

  static int calculateStreak(
    List<DateTime> activityDates, {
    DateTime? now,
  }) {
    if (activityDates.isEmpty) return 0;

    final normalizedDates = activityDates
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final mostRecent = normalizedDates.first;
    if (mostRecent != today && mostRecent != yesterday) return 0;

    var streak = 0;
    var expectedDate = mostRecent;

    for (final date in normalizedDates) {
      if (date == expectedDate) {
        streak++;
        expectedDate = expectedDate.subtract(const Duration(days: 1));
      } else if (date.isBefore(expectedDate)) {
        break;
      }
    }

    return streak;
  }

  static int calculateLongestStreak(List<DateTime> activityDates) {
    if (activityDates.isEmpty) return 0;

    final normalized = activityDates
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();

    var best = 0;
    var run = 0;
    DateTime? prev;

    for (final date in normalized) {
      if (prev != null && date.difference(prev).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = date;
    }

    return best;
  }

  /// Consecutive days committing to all 5 daily prayers on time
  /// (`mosque`, `congregation`, or `individual`).
  static ({int current, int longest, DateTime? lastActiveDate})
      computeAllFiveStreak(
    List<PrayerLog> logs, {
    DateTime? now,
  }) {
    final recordedByDay = <DateTime, Set<PrayerName>>{};
    for (final log in logs) {
      if (!log.status.isRecorded) continue;
      final day = DateTime(log.date.year, log.date.month, log.date.day);
      recordedByDay.putIfAbsent(day, () => <PrayerName>{}).add(log.prayer);
    }

    final qualifyingDays = recordedByDay.entries
        .where((e) => e.value.length == PrayerName.values.length)
        .map((e) => e.key)
        .toList()
      ..sort();

    return (
      current: calculateStreak(qualifyingDays, now: now),
      longest: calculateLongestStreak(qualifyingDays),
      lastActiveDate: qualifyingDays.isNotEmpty ? qualifyingDays.last : null,
    );
  }

  /// Consecutive days praying Fajr on time
  /// (`mosque`, `congregation`, or `individual`).
  static ({int current, int longest, DateTime? lastActiveDate})
      computeFajrStreak(
    List<PrayerLog> logs, {
    DateTime? now,
  }) {
    final fajrDays = <DateTime>{};
    for (final log in logs) {
      if (log.prayer == PrayerName.fajr && log.status.isRecorded) {
        fajrDays.add(DateTime(log.date.year, log.date.month, log.date.day));
      }
    }

    final sorted = fajrDays.toList()..sort();
    return (
      current: calculateStreak(sorted, now: now),
      longest: calculateLongestStreak(sorted),
      lastActiveDate: sorted.isNotEmpty ? sorted.last : null,
    );
  }

  static double streakBonusMultiplier(int streak) {
    if (streak >= 100) return 1.5;
    if (streak >= 30) return 1.25;
    if (streak >= 14) return 1.15;
    if (streak >= 7) return 1.1;
    return 1.0;
  }

  static int streakBonusPercent(int streak) {
    if (streak >= 100) return 50;
    if (streak >= 30) return 25;
    if (streak >= 14) return 15;
    if (streak >= 7) return 10;
    return 0;
  }

  static int? checkStreakMilestone(int oldStreak, int newStreak) {
    for (final milestone in milestones) {
      if (oldStreak < milestone && newStreak >= milestone) return milestone;
    }
    return null;
  }

  static List<int> checkAllMilestones(int oldStreak, int newStreak) {
    final reached = <int>[];
    for (final milestone in milestones) {
      if (oldStreak < milestone && newStreak >= milestone) {
        reached.add(milestone);
      }
    }
    return reached;
  }

  static bool isStreakActive(DateTime? lastActiveDate) {
    if (lastActiveDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final lastActive = DateTime(
      lastActiveDate.year,
      lastActiveDate.month,
      lastActiveDate.day,
    );
    return lastActive == today || lastActive == yesterday;
  }

  static bool hasActivityToday(DateTime? lastActiveDate) {
    if (lastActiveDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastActive = DateTime(
      lastActiveDate.year,
      lastActiveDate.month,
      lastActiveDate.day,
    );
    return lastActive == today;
  }

  static int? nextMilestone(int currentStreak) {
    for (final milestone in milestones) {
      if (currentStreak < milestone) return milestone;
    }
    return null;
  }

  static double progressToNextMilestone(int currentStreak) {
    final next = nextMilestone(currentStreak);
    if (next == null) return 1.0;
    int previous = 0;
    for (final milestone in milestones) {
      if (milestone >= next) break;
      if (currentStreak >= milestone) previous = milestone;
    }
    final range = next - previous;
    if (range <= 0) return 1.0;
    return (currentStreak - previous) / range;
  }
}
