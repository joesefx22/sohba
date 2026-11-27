import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../data/local/local_prayer_store.dart';
import '../data/sync/sync_queue.dart';
import '../models/prayer_log.dart';
import 'home_widget_service.dart';

class PushNotificationService {
  PushNotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static void Function(String? payload)? onTap;

  static FlutterLocalNotificationsPlugin get plugin => _plugin;
  static bool get isInitialized => _initialized;

  static const channelAdhan = 'sohba.adhan.v3';
  static const channelPrayer = 'sohba.prayer';
  static const channelStreak = 'sohba.streak';
  static const channelBadge = 'sohba.badge';
  static const channelSystem = 'sohba.system';

  static const _channelSpecs = <({String id, String name, String desc})>[
    (id: channelAdhan,  name: 'الأذان',      desc: 'صوت الأذان عند دخول وقت الصلاة'),
    (id: channelPrayer, name: 'تنبيه الصلاة', desc: 'تذكير قبل وبعد الأذان'),
    (id: channelStreak, name: 'المواصلة',    desc: 'تذكير قبل منتصف الليل'),
    (id: channelBadge,  name: 'الميداليات',   desc: 'عند فتح ميدالية جديدة'),
    (id: channelSystem, name: 'تنبيهات عامة', desc: 'إشعارات النظام'),
  ];

  static Future<void> init({
    void Function(String? payload)? onTap,
  }) async {
    if (_initialized) return;
    PushNotificationService.onTap = onTap;

    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings =
        InitializationSettings(android: androidSettings, iOS: iosSettings);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (res) {
        PushNotificationService.onTap?.call(res.payload);
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        for (final spec in _channelSpecs) {
          final isAdhan = spec.id == channelAdhan;
          await android.createNotificationChannel(
            AndroidNotificationChannel(
              spec.id,
              spec.name,
              description: spec.desc,
              importance: isAdhan ? Importance.max : Importance.high,
              playSound: true,
              sound: isAdhan
                  ? const RawResourceAndroidNotificationSound('adhan')
                  : null,
            ),
          );
        }
      }
    }

    _initialized = true;
    debugPrint('PushNotificationService: initialized');
  }

  static Future<bool> requestPermissions() async {
    if (!_initialized) return false;
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return false;
      final granted = await android.requestNotificationsPermission();
      try {
        await android.requestExactAlarmsPermission();
      } catch (_) {}
      return granted ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await ios?.requestPermissions(
        alert: true, badge: true, sound: true,
      );
      return granted ?? false;
    }
    return true;
  }

  static Future<bool> hasPermission() async {
    if (!_initialized) return false;
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final settings = await ios?.checkPermissions();
      return settings?.isEnabled ?? false;
    }
    return true;
  }

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required String channelId,
    String? payload,
    bool playSound = true,
    bool isAdhan = false,
    List<AndroidNotificationAction>? actions,
  }) async {
    if (!_initialized) return;
    if (when.isBefore(DateTime.now())) return;

    final tzWhen = tz.TZDateTime.from(when, tz.local);
    final androidSound = (isAdhan && playSound)
        ? const RawResourceAndroidNotificationSound('adhan')
        : null;
    final spec = _channelSpecs.firstWhere((s) => s.id == channelId);

    final androidDetails = AndroidNotificationDetails(
      channelId,
      spec.name,
      channelDescription: spec.desc,
      importance: isAdhan ? Importance.max : Importance.high,
      priority: isAdhan ? Priority.max : Priority.high,
      playSound: playSound,
      sound: androidSound,
      enableVibration: true,
      category: isAdhan
          ? AndroidNotificationCategory.alarm
          : AndroidNotificationCategory.reminder,
      fullScreenIntent: isAdhan,
      visibility: NotificationVisibility.public,
      actions: actions,
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: playSound,
      sound: (isAdhan && playSound) ? 'adhan.mp3' : null,
      interruptionLevel:
          isAdhan ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
    );

    final details =
        NotificationDetails(android: androidDetails, iOS: iosDetails);

    try {
      await _plugin.zonedSchedule(
        id, title, body, tzWhen, details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } on PlatformException catch (e) {
      if (e.code == 'exact_alarms_not_permitted') {
        await _plugin.zonedSchedule(
          id, title, body, tzWhen, details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } else {
        rethrow;
      }
    }
  }

  /// جدولة أذان مع أزرار تسجيل سريع
  static Future<void> scheduleAdhanWithActions({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    required PrayerName prayer,
    required DateTime date,
  }) async {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final payload = '${prayer.name}|$dateStr';
    await schedule(
      id: id,
      title: title,
      body: body,
      when: when,
      channelId: channelAdhan,
      payload: payload,
      playSound: true,
      isAdhan: true,
      actions: [
        const AndroidNotificationAction(
          'action_mosque',
          'في المسجد (+50)',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        const AndroidNotificationAction(
          'action_congregation',
          'جماعة (+27)',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        const AndroidNotificationAction(
          'action_individual',
          'فردي (+1)',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );
  }

  static Future<void> cancel(int id) => _plugin.cancel(id);
  static Future<void> cancelAll() => _plugin.cancelAll();
  static Future<List<PendingNotificationRequest>> pending() =>
      _plugin.pendingNotificationRequests();
}

/// يُستدعى في الخلفية عند الضغط على زر داخل إشعار الأذان
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  final actionId = response.actionId;
  final payload = response.payload;
  if (actionId == null || payload == null) return;

  final parts = payload.split('|');
  if (parts.length != 2) return;

  final prayer = PrayerName.values.byName(parts[0]);
  final date = DateTime.parse(parts[1]);

  final status = switch (actionId) {
    'action_mosque' => PrayerStatus.mosque,
    'action_congregation' => PrayerStatus.congregation,
    'action_individual' => PrayerStatus.individual,
    _ => null,
  };
  if (status == null) return;

  final hasanat = status.hasanat;
  final userId =
      Supabase.instance.client.auth.currentUser?.id ?? 'local_user';

  final log = PrayerLog(
    id: PrayerLog.makeId(userId, date, prayer),
    userId: userId,
    date: date,
    prayer: prayer,
    status: status,
    hasanat: hasanat,
    recordedAt: DateTime.now(),
  );

  await LocalPrayerStore.instance.save(log);
  await SyncQueue.instance.enqueue(SyncItem(
    id: '${log.id}_${DateTime.now().millisecondsSinceEpoch}',
    table: 'prayer_logs',
    op: SyncOp.upsert,
    payload: log.toJson(),
    createdAt: DateTime.now(),
  ));

  await HomeWidgetService.updateFromLocal(date);
}