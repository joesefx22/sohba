import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/config/env_config.dart';
import 'package:sohba/core/data/sync/sync_service.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/sohba/group_provider.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/core/services/notification_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/lock/lock_provider.dart';
import 'package:sohba/features/lessons/daily_lesson_provider.dart';
import 'package:sohba/features/sohba/challenge_provider.dart';
import 'package:sohba/features/profile/himmah_provider.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'package:sohba/features/achievements/habit_streak_provider.dart';
import 'package:sohba/features/profile/ledger_provider.dart';
import 'package:sohba/features/sohba/leaderboard_provider.dart';
import 'package:sohba/core/theme/theme_provider.dart';
import 'package:sohba/features/shell/splash_page.dart';
import 'package:sohba/core/services/adhan_audio_service.dart';
import 'package:sohba/core/services/push_notification_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_boundary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorBoundary.install();

  final initialThemeMode = await ThemeProvider.readInitialMode();

  await EnvConfig.load();
  if (!EnvConfig.isConfigured) {
    runApp(_ConfigErrorApp(themeMode: initialThemeMode));
    return;
  }

  // 1) Supabase — حرجة
  try {
    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      // ignore: deprecated_member_use
      anonKey: EnvConfig.supabaseAnonKey,
    );
  } catch (e, s) {
    debugPrint('❌ Supabase.initialize failed: $e\n$s');
    runApp(_ConfigErrorApp(themeMode: initialThemeMode));
    return;
  }

  // 2) الإشعارات — غير حرجة
  try {
    await PushNotificationService.init(
      onTap: (payload) => debugPrint('Notification tapped: $payload'),
    );
  } catch (e, s) {
    debugPrint('⚠️ PushNotificationService.init failed: $e\n$s');
  }

  // 3) الصوت — غير حرجة
  try {
    await AdhanAudioService.init();
  } catch (e, s) {
    debugPrint('⚠️ AdhanAudioService.init failed: $e\n$s');
  }

  // 4) المزامنة — غير حرجة
  try {
    SyncService.instance.start();
  } catch (e, s) {
    debugPrint('⚠️ SyncService.start failed: $e\n$s');
  }

  runApp(SohbaApp(initialThemeMode: initialThemeMode));
}

class SohbaApp extends StatelessWidget {
  const SohbaApp({
    super.key,
    this.initialThemeMode = ThemeMode.system,
  });

  final ThemeMode initialThemeMode;

  @override
  Widget build(BuildContext context) {
    return ErrorBoundary(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(initialMode: initialThemeMode),
          ),
          ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
          ChangeNotifierProvider(create: (_) => GroupProvider()),
          ChangeNotifierProvider(create: (_) => PrayerProvider()),
          ChangeNotifierProvider(create: (_) => BadgeProvider()),
          ChangeNotifierProvider(create: (_) => StreakProvider()),
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider(create: (_) => LockProvider()),
          ChangeNotifierProvider(create: (_) => DailyLessonProvider()),
          ChangeNotifierProvider(create: (_) => ChallengeProvider()),
          ChangeNotifierProvider(create: (_) => HimmahProvider()),
          ChangeNotifierProvider(create: (_) => TitleProvider()),
          ChangeNotifierProvider(create: (_) => HabitStreakProvider()),
          ChangeNotifierProvider(create: (_) => LedgerProvider()),
          ChangeNotifierProvider(create: (_) => LeaderboardProvider()),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, themeProvider, _) => MaterialApp(
            title: 'صحبة',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeProvider.themeMode,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('ar'), Locale('en')],
            locale: const Locale('ar'),
            home: const SplashPage(),
            routes: {'/splash': (_) => const SplashPage()},
          ),
        ),
      ),
    );
  }
}

class _ConfigErrorApp extends StatelessWidget {
  const _ConfigErrorApp({required this.themeMode});

  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: Builder(
          builder: (context) {
            final p = context.sohba;
            return Scaffold(
              backgroundColor: p.background,
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: p.error),
                      const SizedBox(height: 16),
                      Text(
                        'إعدادات ناقصة',
                        style: AppText.heading.copyWith(
                          fontSize: 22,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'تأكد من وجود .env فيه SUPABASE_URL و SUPABASE_ANON_KEY',
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}
