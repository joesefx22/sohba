import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/prayer_log.dart';
import 'adhan_service.dart';
import 'notification_service.dart';
import 'prayer_engine.dart';
import 'push_notification_service.dart';

class NotificationScheduler {
  NotificationScheduler._();

  // Deterministic IDs — 2 days × 5 prayers
  // Day 0 adhan: 1000-1004, Day 1: 1010-1014
  // Day 0 reminders: 2000-2004, Day 1: 2010-2014
  static const int _idAdhanBase    = 1000;
  static const int _idReminderBase = 2000;
  static const int _idStreak       = 3000;

  /// Full reschedule — app start + after any preference change.
  static Future<void> rescheduleAll() async {
    if (!PushNotificationService.isInitialized) {
      debugPrint('NotificationScheduler: plugin not initialized');
      return;
    }

    final enabled = await NotificationService.isEnabled();
    if (!enabled) {
      await PushNotificationService.cancelAll();
      debugPrint('NotificationScheduler: notifications disabled');
      return;
    }

    await PushNotificationService.cancelAll();
    await _schedulePrayerAdhans();
    await _scheduleStreakReminder();

    final pending = await PushNotificationService.pending();
    debugPrint('NotificationScheduler: ${pending.length} scheduled');
  }

  // ============================================
  // ADHAN + REMINDERS (2-day lookahead)
  // ============================================
  static Future<void> _schedulePrayerAdhans() async {
    final adhanEnabled = await NotificationService.isAdhanEnabled();
    final reminderMinutes = await NotificationService.reminderMinutes();
    final now = DateTime.now();

    for (var dayOffset = 0; dayOffset < 2; dayOffset++) {
      final baseDate = DateTime(now.year, now.month, now.day)
          .add(Duration(days: dayOffset));

      for (var i = 0; i < PrayerName.values.length; i++) {
        final prayer = PrayerName.values[i];
        final adhanTime = AdhanService.timeFor(prayer, onDate: baseDate);
        if (adhanTime.isBefore(now)) continue;

        // اليوم المرجعي للصلاة (لو الفجر 3ص يبقى يوم أمس)
        final prayerDay = PrayerEngine.currentPrayerDay(adhanTime);
        final id = _idAdhanBase + (dayOffset * 10) + i;

        // ════════ Adhan with quick-record actions ════════
        if (adhanEnabled) {
          await PushNotificationService.scheduleAdhanWithActions(
            id: id,
            title: 'حان وقت ${prayer.arabicName}',
            body: _adhanBody(prayer),
            when: adhanTime,
            prayer: prayer,
            date: prayerDay,
          );
        }

        // ════════ Pre-adhan reminder ════════
        if (reminderMinutes > 0) {
          final reminderTime =
              adhanTime.subtract(Duration(minutes: reminderMinutes));
          if (reminderTime.isAfter(now)) {
            await PushNotificationService.schedule(
              id: _idReminderBase + (dayOffset * 10) + i,
              title: '${prayer.arabicName} بعد $reminderMinutes دقيقة',
              body: 'استعد للصلاة — الأذان يقترب',
              when: reminderTime,
              channelId: PushNotificationService.channelPrayer,
              payload: 'prayer:${prayer.name}:reminder',
            );
          }
        }
      }
    }
  }

  static String _adhanBody(PrayerName prayer) {
    switch (prayer) {
      case PrayerName.fajr:
        return 'الصلاة خير من النوم — قم إلى الفجر';
      case PrayerName.dhuhr:
        return 'توقف عن العمل واسترح — حان وقت الظهر';
      case PrayerName.asr:
        return 'حافظ على الصلاة الوسطى — حان وقت العصر';
      case PrayerName.maghrib:
        return 'ادعُ ربك قبل المغرب — حان وقت المغرب';
      case PrayerName.isha:
        return 'اختم يومك بالصلاة — حان وقت العشاء';
    }
  }

  // ============================================
  // STREAK REMINDER
  // ============================================
  static Future<void> _scheduleStreakReminder() async {
    final enabled = await NotificationService.isStreakReminderEnabled();
    if (!enabled) return;

    final hour = await NotificationService.streakReminderHour();
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, hour);
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }

    await PushNotificationService.schedule(
      id: _idStreak,
      title: 'حافظ على مواصلتك',
      body: 'سجّل صلوات اليوم — كل صلاة قربة إلى الله',
      when: target,
      channelId: PushNotificationService.channelStreak,
      payload: 'streak',
    );
  }

  // ============================================
  // ONE-OFF
  // ============================================
  static Future<void> showBadgeUnlock({
    required String badgeName,
    required String description,
  }) async {
    if (!PushNotificationService.isInitialized) return;
    if (!await NotificationService.isEnabled()) return;

    await PushNotificationService.schedule(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: 'ميدالية جديدة: $badgeName',
      body: description,
      when: DateTime.now().add(const Duration(seconds: 2)),
      channelId: PushNotificationService.channelBadge,
      payload: 'badge:$badgeName',
    );
  }

  static Future<void> showStreakMilestone(int days) async {
    if (!PushNotificationService.isInitialized) return;
    if (!await NotificationService.isEnabled()) return;

    await PushNotificationService.schedule(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 1,
      title: 'مواصلة $days يوم!',
      body: 'ما شاء الله، استمر على الطاعة!',
      when: DateTime.now().add(const Duration(seconds: 2)),
      channelId: PushNotificationService.channelStreak,
      payload: 'streak_milestone:$days',
    );
  }

  // ============================================
  // DEBUG
  // ============================================
  static Future<List<PendingNotificationRequest>> listPending() =>
      PushNotificationService.pending();
  static Future<void> cancelAll() => PushNotificationService.cancelAll();

  static Future<void> sendTest() async {
    await PushNotificationService.schedule(
      id: 9999,
      title: 'إشعار تجريبي',
      body: 'لو شايف الإشعار ده، الإشعارات شغّالة ✅',
      when: DateTime.now().add(const Duration(seconds: 5)),
      channelId: PushNotificationService.channelSystem,
      payload: 'test',
    );
  }
}