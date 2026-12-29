import 'package:flutter/foundation.dart';

import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/prayer/prayer_repository.dart';

class SchedulerService {
  SchedulerService._();

  static Future<int> runDailyMaintenance({
    required String userId,
    required StreakProvider streakProvider,
  }) async {
    int swept = 0;
    try {
      final repo = PrayerRepository();
      swept = await repo.sweepMissedPrayers(userId: userId);

      await streakProvider.loadForUser(userId);
      final lost = await streakProvider.checkAndHandleLoss(userId: userId);
      if (lost != null) debugPrint('Streak lost: $lost');
    } catch (e) {
      debugPrint('SchedulerService: $e');
    }
    return swept;
  }
}
