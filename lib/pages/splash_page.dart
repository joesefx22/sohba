import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../data/local/local_prefs.dart';
import '../providers/auth_provider.dart';
import '../providers/badge_provider.dart';
import '../providers/challenge_provider.dart';
import '../providers/daily_lesson_provider.dart';
import '../providers/group_provider.dart';
import '../providers/habit_streak_provider.dart';
import '../providers/lock_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/prayer_provider.dart';
import '../providers/streak_provider.dart';
import '../providers/title_provider.dart';
import '../services/adhan_scheduler.dart';
import '../services/adhan_service.dart';
import '../services/location_service.dart';
import '../services/notification_scheduler.dart';
import '../services/push_notification_service.dart';
import '../services/scheduler_service.dart';
import '../services/update_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/update_dialog.dart';
import 'auth/login_page.dart';
import 'group/join_group_page.dart';
import 'main_shell_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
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

    // 1) فحص التحديث — محمي
    try {
      final update = await UpdateService.check()
          .timeout(const Duration(seconds: 5));
      if (mounted && update != null) {
        await showUpdateDialog(context, update);
        if (update.force) return;
      }
    } catch (e) {
      debugPrint('SplashPage UpdateService error: $e');
    }

    // 2) الموقع — مع fallback للقيم الافتراضية
    try {
      final loc = await LocationService.current()
          .timeout(const Duration(seconds: 10));
      AdhanService.setLocation(loc.lat, loc.lng);
    } catch (e) {
      debugPrint('SplashPage LocationService error: $e — using defaults');
      AdhanService.setLocation(
        AppConfig.defaultLatitude,
        AppConfig.defaultLongitude,
      );
    }

    // 3) انتظار AuthProvider (بحد أقصى ثانيتين)
    for (int i = 0; i < 20 && auth.status == AuthStatus.unknown; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (!mounted) return;
    if (!auth.isLoggedIn) {
      _go(const LoginPage());
      return;
    }

    final userId = auth.user!.id;

    // 4) طلب إذن الإشعارات — مرة واحدة (محمي بالكامل)
    try {
      final asked = await LocalPrefs.instance.getString('notif_perm_asked');
      if (asked != '1') {
        await PushNotificationService.requestPermissions();
        await LocalPrefs.instance.setString('notif_perm_asked', '1');
      }
    } catch (e) {
      debugPrint('SplashPage auto permission: $e');
    }

    // 5) SchedulerService — محمي
    try {
      await SchedulerService.runDailyMaintenance(
        userId: userId,
        streakProvider: streakProvider,
      );
    } catch (e) {
      debugPrint('SplashPage SchedulerService error: $e');
    }

    if (!mounted) return;

    // 6) التحميلات المتوازية — كل واحدة محمية على حدة
    await Future.wait<void>([
      _safe('group', () => groupProvider.loadForUser(userId)),
      _safe('prayer', prayerProvider.load),
      _safe('badge', () => badgeProvider.loadForUser(userId)),
      _safe('streak', () => streakProvider.loadForUser(userId)),
      _safe('notification', () => notificationProvider.loadForUser(userId)),
      _safe('refreshProfile', auth.refreshProfile),
      _safe('titles', () => titleProvider.loadForUser(userId)),
      _safe('habits', () => habitsProvider.loadForUser(userId)),
    ]);

    if (!mounted) return;

    // 7) Lock state — محمي
    await _safe('lock', () => lockProvider.loadFromServer(userId));

    // 8) تحقق نهائي من وجود profile — لو لسه null، صفحة اتصال
    if (auth.profile == null) {
      await _safe('refreshProfile2', auth.refreshProfile);
      if (auth.profile == null) {
        _go(const _ConnectionErrorPage());
        return;
      }
    }

    // 9) مزامنة المسميات — محمي
    await _safe(
      'syncTitles',
      () => titleProvider.syncFromBadges(userId, badgeProvider.unlockedIds),
    );

    // 10) الدرس اليومي — محمي
    await _safe('lessons', () => lessonProvider.loadForUser(userId));

    // 11) التحديات (لو فيه مجموعة) — محمي
    final g = groupProvider.group;
    if (g != null) {
      await _safe(
        'challenge',
        () => challengeProvider.loadForGroup(g['id'] as String),
      );
    }

    if (!mounted) return;

    // 12) الجدولة الخلفية — آمنة مسبقاً بـ catchError
    AdhanScheduler.init().catchError((e) => debugPrint('Adhan err: $e'));
    NotificationScheduler.rescheduleAll()
        .catchError((e) => debugPrint('Notif err: $e'));

    // 13) انتقل للصفحة المناسبة
    _go(groupProvider.hasGroup
        ? const MainShellPage()
        : const JoinGroupPage());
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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.mosque, size: 92, color: AppColors.gold),
              const SizedBox(height: 28),
              Text(
                AppConfig.appName,
                style: AppText.heading.copyWith(
                  fontSize: 52,
                  color: AppColors.gold,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                AppConfig.appTagline,
                style: AppText.caption.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 60),
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.emerald,
                ),
              ),
            ],
          ),
        ),
      );
}

class _ConnectionErrorPage extends StatelessWidget {
  const _ConnectionErrorPage();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 64, color: AppColors.warning),
                const SizedBox(height: 16),
                Text(
                  'تعذّر الاتصال',
                  style: AppText.heading.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  'تحقق من اتصالك بالإنترنت وحاول مرة أخرى',
                  textAlign: TextAlign.center,
                  style: AppText.caption,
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