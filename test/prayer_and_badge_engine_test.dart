import 'package:flutter_test/flutter_test.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_engine.dart';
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
      expect(PrayerEngine.rewardsFor(PrayerStatus.missed), (0, 200));
      expect(PrayerEngine.rewardsFor(PrayerStatus.pending), (0, 0));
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
}
