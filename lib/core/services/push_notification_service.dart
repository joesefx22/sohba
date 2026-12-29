import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/data/local/local_prayer_store.dart';
import 'package:sohba/core/data/local/local_prefs.dart';
import 'package:sohba/core/data/sync/sync_queue.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/prayer/prayer_repository.dart';

import 'home_widget_service.dart';

class PushNotificationService {
  PushNotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Whether Android accepted the custom `raw/adhan` channel sound.
  /// When false, schedules fall back to the default system notification sound.
  static bool _adhanSoundAvailable = false;

  static void Function(String? payload)? onTap;

  static bool get isInitialized => _initialized;

  static const channelAdhan = 'sohba.adhan.v3';
  static const channelPrayer = 'sohba.prayer';
  static const channelStreak = 'sohba.streak';
  static const channelBadge = 'sohba.badge';
  static const channelSystem = 'sohba.system';

  static const _channelSpecs = <({String id, String name, String desc})>[
    (id: channelAdhan, name: 'الأذان', desc: 'صوت الأذان عند دخول وقت الصلاة'),
    (id: channelPrayer, name: 'تنبيه الصلاة', desc: 'تذكير قبل وبعد الأذان'),
    (id: channelStreak, name: 'المواصلة', desc: 'تذكير قبل منتصف الليل'),
    (id: channelBadge, name: 'الميداليات', desc: 'عند فتح ميدالية جديدة'),
    (id: channelSystem, name: 'تنبيهات عامة', desc: 'إشعارات النظام'),
  ];

  static Future<void> init({
    void Function(String? payload)? onTap,
  }) async {
    if (_initialized) return;
    PushNotificationService.onTap = onTap;

    // 1) Timezone initialization (required for local scheduled alarms).
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(AppConfig.timezone));
    } catch (e, s) {
      debugPrint('PushNotificationService timezone init failed: $e\n$s');
    }

    // 2) Plugin initialization.
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings =
        InitializationSettings(android: androidSettings, iOS: iosSettings);

    try {
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (res) {
          PushNotificationService.onTap?.call(res.payload);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
    } catch (e, s) {
      debugPrint('PushNotificationService plugin.initialize failed: $e\n$s');
      return;
    }

    // 3) Android notification channels (with safe fallback if raw sound fails).
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        for (final spec in _channelSpecs) {
          final isAdhan = spec.id == channelAdhan;
          final ok = await _createChannelSafe(
            android,
            id: spec.id,
            name: spec.name,
            desc: spec.desc,
            importance: isAdhan ? Importance.max : Importance.high,
            rawSoundName: isAdhan ? 'adhan' : null,
          );
          if (isAdhan) _adhanSoundAvailable = ok;
        }
      }
    }

    _initialized = true;
    debugPrint(
      'PushNotificationService: initialized '
      '(adhan sound available: $_adhanSoundAvailable)',
    );
  }

  /// Creates an Android notification channel with optional custom raw sound,
  /// falling back to the default sound if creating with the raw sound fails.
  static Future<bool> _createChannelSafe(
    AndroidFlutterLocalNotificationsPlugin android, {
    required String id,
    required String name,
    required String desc,
    required Importance importance,
    String? rawSoundName,
  }) async {
    if (rawSoundName != null) {
      try {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            id,
            name,
            description: desc,
            importance: importance,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(rawSoundName),
          ),
        );
        return true;
      } catch (e) {
        debugPrint(
          'Channel "$id" with sound "$rawSoundName" failed: $e '
          '— falling back to default sound',
        );
      }
    }

    try {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          id,
          name,
          description: desc,
          importance: importance,
          playSound: true,
        ),
      );
    } catch (e) {
      debugPrint('Channel "$id" fallback creation failed: $e');
    }
    return false;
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
        alert: true,
        badge: true,
        sound: true,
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

    try {
      final tzWhen = tz.TZDateTime.from(when, tz.local);
      final useCustomSound = isAdhan && playSound && _adhanSoundAvailable;
      final androidSound = useCustomSound
          ? const RawResourceAndroidNotificationSound('adhan')
          : null;

      final spec = _channelSpecs.firstWhere(
        (s) => s.id == channelId,
        orElse: () => (id: channelId, name: channelId, desc: channelId),
      );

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
        sound: useCustomSound ? 'adhan.mp3' : null,
        interruptionLevel: isAdhan
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzWhen,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: payload,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } on PlatformException catch (e) {
        if (e.code == 'exact_alarms_not_permitted') {
          await _plugin.zonedSchedule(
            id,
            title,
            body,
            tzWhen,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } else {
          debugPrint('schedule[$id] PlatformException(${e.code}): ${e.message}');
        }
      }
    } catch (e, s) {
      debugPrint('schedule[$id] unexpected error: $e\n$s');
    }
  }

  /// Schedules an adhan notification with inline quick-record action buttons.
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

  static Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('cancelAll failed: $e');
    }
  }

  static Future<List<PendingNotificationRequest>> pending() async {
    try {
      return await _plugin.pendingNotificationRequests();
    } catch (e) {
      debugPrint('pending() failed: $e');
      return const <PendingNotificationRequest>[];
    }
  }
}

/// Invoked in the background when a user taps a quick-record action on an adhan
/// notification.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  try {
    final actionId = response.actionId;
    final payload = response.payload;
    if (actionId == null || payload == null) return;

    final parts = payload.split('|');
    if (parts.length != 2) return;

    final PrayerName prayer;
    try {
      prayer = PrayerName.values.byName(parts[0]);
    } catch (_) {
      return;
    }
    final DateTime date;
    try {
      date = DateTime.parse(parts[1]);
    } catch (_) {
      return;
    }

    final status = switch (actionId) {
      'action_mosque' => PrayerStatus.mosque,
      'action_congregation' => PrayerStatus.congregation,
      'action_individual' => PrayerStatus.individual,
      _ => null,
    };
    if (status == null) return;

    final hasanat = status.hasanat;
    String? userId;
    try {
      userId = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}
    userId ??= await LocalPrefs.instance.getCachedUserId();

    final effectiveUserId = userId ?? 'local_user';

    final log = PrayerLog(
      id: PrayerLog.makeId(effectiveUserId, date, prayer),
      userId: effectiveUserId,
      date: date,
      prayer: prayer,
      status: status,
      hasanat: hasanat,
      recordedAt: DateTime.now(),
    );

    try {
      await LocalPrayerStore.instance.save(log);
    } catch (e) {
      debugPrint('background: LocalPrayerStore.save failed: $e');
    }

    if (userId != null && userId.isNotEmpty) {
      try {
        await SyncQueue.instance.enqueue(
          PrayerRepository.buildRecordPrayerSyncItem(log),
        );
      } catch (e) {
        debugPrint('background: SyncQueue.enqueue failed: $e');
      }
    }

    try {
      await HomeWidgetService.updateFromLocal(date);
    } catch (e) {
      debugPrint('background: HomeWidgetService.update failed: $e');
    }
  } catch (e, s) {
    debugPrint('notificationTapBackground fatal: $e\n$s');
  }
}
