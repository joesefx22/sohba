import 'package:flutter_test/flutter_test.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_engine.dart';
import 'package:sohba/features/achievements/streak_service.dart';
import 'package:sohba/features/prayer/prayer_engine.dart';
import 'package:sohba/features/prayer/prayer_log.dart';

void main() {
  setUpAll(() {
    AdhanService.setLocation(
      AppConfig.defaultLatitude,
      AppConfig.defaultLongitude,
    );
  });

  group('PrayerEngine', () {
    test('returns expected hasanat and sayyiat rewards per status', () {
      expect(PrayerEngine.rewardsFor(PrayerStatus.mosque), (50, 0));
      expect(PrayerEngine.rewardsFor(PrayerStatus.congregation), (27, 0));
      expect(PrayerEngine.rewardsFor(PrayerStatus.individual), (1, 0));
      expect(PrayerEngine.rewardsFor(PrayerStatus.qada), (0, 0));
      expect(PrayerEngine.rewardsFor(PrayerStatus.missed), (0, 200));
      expect(PrayerEngine.rewardsFor(PrayerStatus.pending), (0, 0));
    });

    test('parses PrayerStatus.qada cleanly without downgrading to missed', () {
      final log = PrayerLog.fromJson({
        'id': 'u1_20260615_fajr',
        'user_id': 'u1',
        'date': '2026-06-15',
        'prayer': 'fajr',
        'status': 'qada',
        'hasanat': 0,
        'sayyiat': 0,
      });

      expect(log.status, PrayerStatus.qada);
      expect(log.status.arabicLabel, 'قضاء');
      expect(log.status.hasanat, 0);
      expect(log.isRecorded, isFalse);
      expect(log.isQada, isTrue);
      expect(log.isMissed, isFalse);

      // Past-day computeStatuses preserves qada instead of turning it to missed.
      final pastDate = DateTime(2026, 6, 15);
      final statuses = PrayerEngine.computeStatuses(
        date: pastDate,
        logged: {PrayerName.fajr: PrayerStatus.qada},
        now: DateTime(2026, 6, 20, 12, 0),
      );
      expect(statuses[PrayerName.fajr], PrayerStatus.qada);
      expect(statuses[PrayerName.dhuhr], PrayerStatus.missed);
    });

    test('calculates daily total hasanat across all five prayers', () {
      final total = PrayerEngine.totalHasanatForDay({
        PrayerName.fajr: PrayerStatus.mosque,
        PrayerName.dhuhr: PrayerStatus.mosque,
        PrayerName.asr: PrayerStatus.congregation,
        PrayerName.maghrib: PrayerStatus.individual,
        PrayerName.isha: PrayerStatus.pending,
      });

      expect(total, 50 + 50 + 27 + 1);
    });

    test('computes statuses preserving recorded logs and upcoming windows', () {
      final date = DateTime(2026, 6, 15);
      final times = AdhanService.timesForDate(date);
      final midday = times[PrayerName.dhuhr]!.add(const Duration(minutes: 15));

      final statuses = PrayerEngine.computeStatuses(
        date: date,
        logged: {PrayerName.fajr: PrayerStatus.mosque},
        now: midday,
      );

      expect(statuses[PrayerName.fajr], PrayerStatus.mosque);
      expect(statuses[PrayerName.dhuhr], PrayerStatus.pending);
      expect(statuses[PrayerName.asr], PrayerStatus.upcoming);
      expect(statuses[PrayerName.maghrib], PrayerStatus.upcoming);
      expect(statuses[PrayerName.isha], PrayerStatus.upcoming);
    });
  });

  group('BadgeEngine (Phase 5 unified missions)', () {
    test('computes threshold progress accurately', () {
      const badge = Badge(
        id: 'fajr_7',
        nameAr: 'فجر الأسبوع',
        description: 'صلِّ الفجر في المسجد أو جماعة 7 أيام متتالية',
        icon: 'wb_twilight',
        tier: BadgeTier.silver,
        category: BadgeCategory.prayer,
        condition: 'fajr_congregation_streak',
        targetValue: 7,
        rewardHasanat: 150,
      );

      const ctx = BadgeContext(fajrCongregationStreak: 4);
      final progress = BadgeEngine.progressFor(badge, ctx);

      expect(progress.current, 4);
      expect(progress.target, 7);
      expect(progress.ratio, closeTo(4 / 7, 0.001));
      expect(progress.isMet, isFalse);
      expect(progress.progressLabel, '4 / 7 يوم');
    });

    test('computes compound all_of mission sub-requirements on best matching day',
        () {
      const compoundBadge = Badge(
        id: 'day_of_light',
        nameAr: 'يوم النور',
        description: 'الفجر في المسجد مع الضحى والوتر في يوم واحد',
        icon: 'auto_awesome',
        tier: BadgeTier.gold,
        category: BadgeCategory.special,
        condition: 'compound',
        requirements: {
          'all_of': ['fajr_mosque', 'duha', 'witr'],
        },
        rewardHasanat: 250,
      );

      const partialCtx = BadgeContext(
        recentDayFacts: {
          '2026-06-14': ['fajr_mosque'],
          '2026-06-15': ['fajr_mosque', 'witr'],
        },
      );
      final partial = BadgeEngine.progressFor(compoundBadge, partialCtx);
      expect(partial.current, 2);
      expect(partial.target, 3);
      expect(partial.isMet, isFalse);
      expect(partial.requirements.length, 3);
      expect(partial.requirements.where((r) => r.completed).length, 2);

      const completeCtx = BadgeContext(
        recentDayFacts: {
          '2026-06-15': ['fajr_mosque', 'duha', 'witr'],
        },
      );
      final complete = BadgeEngine.progressFor(compoundBadge, completeCtx);
      expect(complete.isMet, isTrue);
      expect(complete.ratio, 1.0);
    });
  });

  group('StreakService (Phase 7 two focused streaks)', () {
    PrayerLog makeLog(DateTime d, PrayerName p, PrayerStatus s) => PrayerLog(
          id: PrayerLog.makeId('u1', d, p),
          userId: 'u1',
          date: d,
          prayer: p,
          status: s,
        );

    List<PrayerLog> fullDay(DateTime d) => [
          for (final p in PrayerName.values) makeLog(d, p, PrayerStatus.mosque),
        ];

    test('computes allFiveStreak and fajrStreak (current + longest) cleanly', () {
      final today = DateTime(2026, 6, 20);
      final logs = <PrayerLog>[
        // Older 4-day full-prayer run (June 10-13)
        ...fullDay(DateTime(2026, 6, 10)),
        ...fullDay(DateTime(2026, 6, 11)),
        ...fullDay(DateTime(2026, 6, 12)),
        ...fullDay(DateTime(2026, 6, 13)),
        // June 17: only Fajr on time, rest qada (counts for Fajr, not all-5)
        makeLog(DateTime(2026, 6, 17), PrayerName.fajr, PrayerStatus.individual),
        makeLog(DateTime(2026, 6, 17), PrayerName.dhuhr, PrayerStatus.qada),
        makeLog(DateTime(2026, 6, 17), PrayerName.asr, PrayerStatus.qada),
        makeLog(DateTime(2026, 6, 17), PrayerName.maghrib, PrayerStatus.qada),
        makeLog(DateTime(2026, 6, 17), PrayerName.isha, PrayerStatus.qada),
        // June 18: Fajr qada (breaks Fajr streak), other 4 mosque
        makeLog(DateTime(2026, 6, 18), PrayerName.fajr, PrayerStatus.qada),
        makeLog(DateTime(2026, 6, 18), PrayerName.dhuhr, PrayerStatus.mosque),
        makeLog(DateTime(2026, 6, 18), PrayerName.asr, PrayerStatus.mosque),
        makeLog(DateTime(2026, 6, 18), PrayerName.maghrib, PrayerStatus.mosque),
        makeLog(DateTime(2026, 6, 18), PrayerName.isha, PrayerStatus.mosque),
        // Current 2-day full-prayer run (June 19-20)
        ...fullDay(DateTime(2026, 6, 19)),
        ...fullDay(DateTime(2026, 6, 20)),
      ];

      final allFive = StreakService.computeAllFiveStreak(logs, now: today);
      expect(allFive.current, 2);
      expect(allFive.longest, 4);

      final fajr = StreakService.computeFajrStreak(logs, now: today);
      expect(fajr.current, 2);
      expect(fajr.longest, 4);
    });
  });
}
