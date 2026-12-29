import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/data/local/local_prefs.dart';
import 'package:sohba/core/data/sync/sync_service.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/sohba/challenge_provider.dart';
import 'package:sohba/features/lessons/daily_lesson_provider.dart';
import 'package:sohba/features/sohba/group_provider.dart';
import 'package:sohba/features/achievements/habit_streak_provider.dart';
import 'package:sohba/features/lock/lock_provider.dart';
import 'package:sohba/core/services/notification_provider.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'package:sohba/core/services/adhan_scheduler.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/core/services/home_widget_service.dart';
import 'package:sohba/core/services/location_service.dart';
import 'package:sohba/core/services/notification_scheduler.dart';
import 'package:sohba/core/services/push_notification_service.dart';
import 'package:sohba/core/services/scheduler_service.dart';
import 'package:sohba/core/services/update_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/update_dialog.dart';
import 'package:sohba/features/auth/login_page.dart';
import 'package:sohba/features/sohba/join_group_page.dart';
import 'main_shell_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  static const Duration _locationTimeout = Duration(seconds: 2);
  static const Duration _updateTimeout = Duration(seconds: 2);
  static const Duration _networkBootTimeout = Duration(seconds: 3);

  bool _routed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _route());
  }

  Future<void> _route() async {
    if (_routed) return;
    _routed = true;

    final auth = context.read<AuthProvider>();
    final streakProvider = context.read<StreakProvider>();
    final groupProvider = context.read<GroupProvider>();
    final prayerProvider = context.read<PrayerProvider>();
    final badgeProvider = context.read<BadgeProvider>();
    final notificationProvider = context.read<NotificationProvider>();
    final lessonProvider = context.read<DailyLessonProvider>();
    final lockProvider = context.read<LockProvider>();
    final challengeProvider = context.read<ChallengeProvider>();
    final titleProvider = context.read<TitleProvider>();
    final habitsProvider = context.read<HabitStreakProvider>();

    AdhanService.setLocation(
      AppConfig.defaultLatitude,
      AppConfig.defaultLongitude,
    );

    final connectivityFuture = _isOnline();
    final locationFuture = _loadLocationSafe();

    final authWaitFuture = _waitForAuth(auth);
    final results = await Future.wait<dynamic>([
      connectivityFuture,
      locationFuture,
      authWaitFuture,
    ]);
    final online = results[0] as bool;

    if (!mounted) return;

    if (online) {
      try {
        final update = await UpdateService.check().timeout(_updateTimeout);
        if (mounted && update != null) {
          await showUpdateDialog(context, update);
          if (update.force) return;
        }
      } catch (e) {
        debugPrint('SplashPage UpdateService skipped/error: $e');
      }
    }

    if (!mounted) return;
    final user = auth.user;
    if (!auth.isLoggedIn || user == null) {
      _go(const LoginPage());
      return;
    }

    final userId = user.id;

    await Future.wait<void>([
      _safe('cachedProfile', () => auth.loadCachedProfile(userId)),
      _safe('cachedGroup', groupProvider.loadCachedGroup),
      _safe('prayer', prayerProvider.load),
    ]);
    unawaited(
      _safe(
        'homeWidget',
        () => HomeWidgetService.updateFromLocal(prayerProvider.todayDate),
      ),
    );
    lockProvider.syncFromProfile(auth.profile);

    if (!mounted) return;

    await _safe('notifPermission', () async {
      final asked = await LocalPrefs.instance.getString('notif_perm_asked');
      if (asked != '1') {
        await PushNotificationService.requestPermissions()
            .timeout(const Duration(seconds: 2));
        await LocalPrefs.instance.setString('notif_perm_asked', '1');
      }
    });

    if (online) {
      try {
        await Future.wait<void>([
          _safe('refreshProfile', auth.refreshProfile),
          _safe('group', () => groupProvider.loadForUser(userId)),
          _safe('lock', () => lockProvider.loadFromServer(userId)),
        ]).timeout(_networkBootTimeout);
      } catch (e) {
        debugPrint(
          'SplashPage core sync timed out — continuing with cache: $e',
        );
      }
    }

    if (!mounted) return;

    if (auth.profile == null) {
      if (online) {
        await _safe(
          'refreshProfile2',
          () => auth.refreshProfile().timeout(_networkBootTimeout),
        );
      }
      if (!mounted) return;
      if (auth.profile == null) {
        _go(const _ConnectionErrorPage());
        return;
      }
    }

    final cachedGroupId = await LocalPrefs.instance.getCachedGroupId();
    final hasGroup = groupProvider.hasGroup ||
        auth.currentGroupId != null ||
        (cachedGroupId != null && cachedGroupId.isNotEmpty);

    unawaited(
      _warmBackgroundData(
        online: online,
        userId: userId,
        groupId: (groupProvider.group?['id'] as String?) ??
            auth.currentGroupId ??
            cachedGroupId,
        authProvider: auth,
        lockProvider: lockProvider,
        streakProvider: streakProvider,
        badgeProvider: badgeProvider,
        notificationProvider: notificationProvider,
        titleProvider: titleProvider,
        habitsProvider: habitsProvider,
        lessonProvider: lessonProvider,
        challengeProvider: challengeProvider,
      ),
    );

    AdhanScheduler.init().catchError((e) => debugPrint('Adhan err: $e'));
    NotificationScheduler.rescheduleAll()
        .catchError((e) => debugPrint('Notif err: $e'));

    if (!mounted) return;

    _go(hasGroup ? const MainShellPage() : const JoinGroupPage());
  }

  Future<bool> _isOnline() async {
    try {
      final results = await Connectivity()
          .checkConnectivity()
          .timeout(const Duration(seconds: 2));
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<void> _loadLocationSafe() async {
    try {
      final loc = await LocationService.current().timeout(_locationTimeout);
      AdhanService.setLocation(loc.lat, loc.lng);
    } catch (e) {
      debugPrint('SplashPage LocationService error: $e — using defaults');
      AdhanService.setLocation(
        AppConfig.defaultLatitude,
        AppConfig.defaultLongitude,
      );
    }
  }

  Future<void> _waitForAuth(AuthProvider auth) async {
    for (int i = 0; i < 20 && auth.status == AuthStatus.unknown; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> _warmBackgroundData({
    required bool online,
    required String userId,
    required String? groupId,
    required AuthProvider authProvider,
    required LockProvider lockProvider,
    required StreakProvider streakProvider,
    required BadgeProvider badgeProvider,
    required NotificationProvider notificationProvider,
    required TitleProvider titleProvider,
    required HabitStreakProvider habitsProvider,
    required DailyLessonProvider lessonProvider,
    required ChallengeProvider challengeProvider,
  }) async {
    await Future.wait<void>([
      _safe('streak', () => streakProvider.loadForUser(userId)),
      _safe('badgeCache', () => badgeProvider.loadCachedForUser(userId)),
    ]);
    if (!online) return;

    await Future.wait<void>([
      _safe('scheduler', () async {
        final swept = await SchedulerService.runDailyMaintenance(
          userId: userId,
          streakProvider: streakProvider,
        );
        if (swept > 0) {
          await SyncService.instance.flushNow(
            timeout: const Duration(seconds: 4),
          );
          await lockProvider.loadFromServer(userId);
          await authProvider.refreshProfile();
        }
      }),
      _safe('badge', () => badgeProvider.loadForUser(userId)),
      _safe('notification', () => notificationProvider.loadForUser(userId)),
      _safe('titles', () => titleProvider.loadForUser(userId)),
      _safe('habits', () => habitsProvider.loadForUser(userId)),
      _safe('lessons', () => lessonProvider.loadForUser(userId)),
      if (groupId != null)
        _safe('challenge', () => challengeProvider.loadForGroup(groupId)),
    ]);

    await _safe(
      'syncTitles',
      () => titleProvider.syncFromBadges(userId, badgeProvider.unlockedIds),
    );
  }

  Future<void> _safe(String label, Future<void> Function() task) async {
    try {
      await task();
    } catch (e, s) {
      debugPrint('SplashPage $label error: $e\n$s');
    }
  }

  void _go(Widget page) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return GlassScaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.mosque, size: 92, color: p.gold),
            const SizedBox(height: 28),
            Text(
              AppConfig.appName,
              style: AppText.heading.copyWith(
                fontSize: 52,
                color: p.isDark ? p.goldBright : p.emerald,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AppConfig.appTagline,
              style: AppText.caption.copyWith(
                fontSize: 15,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 60),
            SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: p.emerald,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionErrorPage extends StatelessWidget {
  const _ConnectionErrorPage();

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return GlassScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 64, color: p.warning),
              const SizedBox(height: 16),
              Text(
                'تعذّر الاتصال',
                style: AppText.heading.copyWith(
                  fontSize: 22,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'تحقق من اتصالك بالإنترنت وحاول مرة أخرى',
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pushNamedAndRemoveUntil(
                  '/splash',
                  (_) => false,
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
