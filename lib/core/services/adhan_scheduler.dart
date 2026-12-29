import 'dart:async';

import 'package:flutter/foundation.dart';

import 'adhan_audio_service.dart';
import 'adhan_service.dart';
import 'notification_service.dart';

/// Schedules foreground adhan playback for today's remaining prayers and
/// refreshes automatically after midnight while the app is running.
class AdhanScheduler {
  AdhanScheduler._();

  static final List<Timer> _timers = [];
  static Timer? _dailyTimer;
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await AdhanAudioService.init();
    await _scheduleToday();
    _scheduleDailyRefresh();
  }

  static void _scheduleDailyRefresh() {
    _dailyTimer?.cancel();
    final now = DateTime.now();
    final tomorrow =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final diff = tomorrow.difference(now) + const Duration(minutes: 1);

    _dailyTimer = Timer(diff, () async {
      await _scheduleToday();
      _scheduleDailyRefresh();
    });
  }

  static void _clearPrayerTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  static Future<void> _scheduleToday() async {
    _clearPrayerTimers();

    final enabled = await NotificationService.isEnabled();
    final adhanEnabled = await NotificationService.isAdhanEnabled();
    if (!enabled || !adhanEnabled) {
      debugPrint('AdhanScheduler: adhan disabled by user');
      return;
    }

    final now = DateTime.now();
    final times = AdhanService.timesForDate(now);

    for (final entry in times.entries) {
      final adhanTime = entry.value;
      if (adhanTime.isBefore(now)) continue;

      final diff = adhanTime.difference(now);
      if (diff.inSeconds < 3) continue;

      final timer = Timer(diff, () async {
        debugPrint('AdhanScheduler: playing adhan for ${entry.key.name}');
        await AdhanAudioService.playIfEnabled();
      });
      _timers.add(timer);

      debugPrint(
        'AdhanScheduler: scheduled ${entry.key.name} in '
        '${diff.inMinutes} min',
      );
    }
  }

  /// Re-schedules foreground adhan timers after settings or location change.
  static Future<void> reschedule() async {
    await AdhanAudioService.init();
    await _scheduleToday();
    if (_initialized) {
      _scheduleDailyRefresh();
    }
  }

  static Future<void> stop() async {
    _dailyTimer?.cancel();
    _dailyTimer = null;
    _clearPrayerTimers();
    _initialized = false;
    await AdhanAudioService.stop();
  }
}
