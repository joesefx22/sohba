import 'package:flutter/material.dart' hide Badge;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/data/sync/sync_service.dart';
import 'package:sohba/core/services/home_widget_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/habit_streak_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'package:sohba/features/achievements/widgets/badge_unlock_animation.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lock/lock_provider.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';
import 'package:sohba/features/prayer/widgets/missed_prayer_confirm_sheet.dart';
import 'package:sohba/features/prayer/widgets/prayer_complete_animation.dart';

/// Outcome of a coordinated prayer recording attempt.
@immutable
class PrayerRecordResult {
  const PrayerRecordResult({
    required this.success,
    required this.status,
    this.cancelled = false,
    this.wasCleared = false,
    this.hasanatEarned = 0,
    this.reachedFullDay = false,
    this.unlockedBadges = const [],
  });

  final bool success;
  final PrayerStatus status;
  final bool cancelled;
  final bool wasCleared;
  final int hasanatEarned;
  final bool reachedFullDay;
  final List<Badge> unlockedBadges;
}

/// Centralized post-prayer recording & synchronization coordinator shared by
/// both `HomePage` and `PrayerPage`.
///
/// Orchestrates:
/// 1. Respectful confirmation Bottom Sheet for [PrayerStatus.missed]
/// 2. Haptic feedback & recording via [PrayerProvider.recordWithStatus]
///    (preserving `LocalPrayerStore` + `SyncQueue` RPC offline fallback)
/// 3. Inline themed feedback toast (`+50 حسنة`, etc.)
/// 4. Android Home Screen Widget refresh via [HomeWidgetService]
/// 5. Profile refresh ([AuthProvider.refreshProfile]), streak & habit updates
///    ([StreakProvider], [HabitStreakProvider])
/// 6. [BadgeProvider] re-evaluation and [BadgeUnlockAnimation] presentation
class PrayerSyncCoordinator {
  PrayerSyncCoordinator._();

  /// Ensures full-day 5/5 modal celebration runs at most once per day per session.
  static final Set<String> _celebratedFullDays = <String>{};

  /// Ensures each unlocked badge celebration is displayed at most once per session.
  static final Set<String> _celebratedBadgeIds = <String>{};

  static Future<PrayerRecordResult> recordPrayer({
    required BuildContext context,
    required PrayerName prayer,
    required PrayerStatus status,
    DateTime? targetDate,
    bool showFeedback = true,
    bool confirmMissed = true,
  }) async {
    final prayerProvider = context.read<PrayerProvider>();
    final authProvider = context.read<AuthProvider>();
    final lockProvider = context.read<LockProvider>();
    final streakProvider = context.read<StreakProvider>();
    final habitStreakProvider = context.read<HabitStreakProvider>();
    final badgeProvider = context.read<BadgeProvider>();
    final titleProvider = context.read<TitleProvider>();

    final effectiveDate = targetDate ?? prayerProvider.selectedDate;
    final previousStatus = prayerProvider.statusFor(
      prayer,
      date: effectiveDate,
    );
    final previousRecordedCount = prayerProvider.recordedCountForDate(
      effectiveDate,
    );
    final isToday = prayerProvider.isSameAsToday(effectiveDate);

    // 1) Guard accidental "missed" taps with a respectful confirmation sheet.
    if (status == PrayerStatus.missed &&
        confirmMissed &&
        previousStatus != PrayerStatus.missed) {
      final confirmed = await MissedPrayerConfirmSheet.show(
        context,
        prayer: prayer,
      );
      if (!confirmed) {
        return PrayerRecordResult(
          success: false,
          status: previousStatus,
          cancelled: true,
        );
      }
      if (!context.mounted) {
        return PrayerRecordResult(
          success: false,
          status: previousStatus,
          cancelled: true,
        );
      }
    }

    // 2) Tactile feedback & authoritative recording through PrayerProvider.
    if (status.isRecorded) {
      HapticFeedback.lightImpact();
    } else if (status == PrayerStatus.pending) {
      HapticFeedback.selectionClick();
    }

    final ok = await prayerProvider.recordWithStatus(
      prayer,
      status,
      targetDate: effectiveDate,
    );

    if (!ok) {
      if (context.mounted && showFeedback) {
        _showErrorSnackBar(context, 'انتهى وقت هذه الصلاة');
      }
      return PrayerRecordResult(
        success: false,
        status: previousStatus,
      );
    }

    final actualStatus = prayerProvider.statusFor(prayer, date: effectiveDate);
    final wasCleared = actualStatus == PrayerStatus.pending;
    final newRecordedCount = prayerProvider.recordedCountForDate(effectiveDate);
    final dayKey = _dayKey(effectiveDate);
    final reachedFullDay = isToday &&
        previousRecordedCount < 5 &&
        newRecordedCount == 5 &&
        !_celebratedFullDays.contains(dayKey);
    final hasanatEarned = wasCleared ? 0 : actualStatus.hasanat;

    if (reachedFullDay) {
      _celebratedFullDays.add(dayKey);
    }

    // 3) Immediate themed inline feedback toast.
    if (context.mounted && showFeedback) {
      _showFeedbackSnackBar(
        context,
        prayer: prayer,
        status: actualStatus,
        wasCleared: wasCleared,
        reachedFullDay: reachedFullDay,
      );
    }

    // 4) Update Android Home Screen Widget immediately from local store.
    await _safeCall(
      'HomeWidgetService.updateFromLocal',
      () => HomeWidgetService.updateFromLocal(prayerProvider.todayDate),
    );

    // 5) Flush queued RPC when online so profile/streak refreshes reflect the
    //    updated server state immediately (returns quickly when offline).
    await _safeCall(
      'SyncService.flushNow',
      () => SyncService.instance.flushNow(timeout: const Duration(seconds: 4)),
    );

    // 6) Synchronize lock state (on missed), profile, streaks, and badges.
    final userId = authProvider.user?.id;
    var unlockedBadges = <Badge>[];

    if (userId != null) {
      if (actualStatus == PrayerStatus.missed) {
        await _safeCall(
          'LockProvider.loadFromServer',
          () => lockProvider.loadFromServer(userId),
        );
      }

      await Future.wait([
        _safeCall('AuthProvider.refreshProfile', authProvider.refreshProfile),
        _safeCall(
          'StreakProvider sync',
          () => actualStatus.isRecorded
              ? streakProvider.recordActivity(userId: userId)
              : streakProvider.loadForUser(userId),
        ),
        _safeCall(
          'HabitStreakProvider.loadForUser',
          () => habitStreakProvider.loadForUser(userId),
        ),
      ]);

      final totalHasanat =
          ((authProvider.profile?['total_hasanat'] ?? 0) as num).toInt();
      final habitMap = habitStreakProvider.badgeFallbackMap;

      if (actualStatus.isRecorded) {
        unlockedBadges = await _evaluateBadges(
          userId: userId,
          badgeProvider: badgeProvider,
          titleProvider: titleProvider,
          fallbackOverallStreak: streakProvider.currentStreak,
          fallbackTotalHasanat: totalHasanat,
          fallbackHabitStreaks: habitMap,
        );
        if (unlockedBadges.isNotEmpty) {
          await _safeCall(
            'AuthProvider.refreshProfile (badge reward)',
            authProvider.refreshProfile,
          );
        }
      } else {
        await _safeCall(
          'BadgeProvider.refreshContext',
          () => badgeProvider.refreshContext(
            userId,
            fallbackOverallStreak: streakProvider.currentStreak,
            fallbackTotalHasanat: totalHasanat,
            fallbackHabitStreaks: habitMap,
          ),
        );
      }
    }

    // 7) Tasteful 5/5 celebration & badge unlock reveals when still mounted.
    if (reachedFullDay && context.mounted) {
      // Allow the 5th flower petal & confetti burst to bloom before showing the
      // calm summary card.
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (context.mounted) {
        await PrayerCompleteAnimation.show(
          context: context,
          prayer: prayer,
          status: actualStatus,
          hasanat: hasanatEarned,
          streak: streakProvider.currentStreak > 0
              ? streakProvider.currentStreak
              : null,
        );
      }
    }

    if (unlockedBadges.isNotEmpty && context.mounted) {
      for (final badge in unlockedBadges) {
        if (!context.mounted) break;
        if (!_celebratedBadgeIds.add(badge.id)) continue;
        await BadgeUnlockAnimation.show(context: context, badge: badge);
      }
      badgeProvider.clearJustUnlocked();
    }

    return PrayerRecordResult(
      success: true,
      status: actualStatus,
      wasCleared: wasCleared,
      hasanatEarned: hasanatEarned,
      reachedFullDay: reachedFullDay,
      unlockedBadges: unlockedBadges,
    );
  }

  static Future<List<Badge>> _evaluateBadges({
    required String userId,
    required BadgeProvider badgeProvider,
    required TitleProvider titleProvider,
    required int fallbackOverallStreak,
    required int fallbackTotalHasanat,
    required Map<String, int> fallbackHabitStreaks,
  }) async {
    try {
      return await badgeProvider.refreshContextAndEvaluate(
        userId,
        titleProvider: titleProvider,
        fallbackOverallStreak: fallbackOverallStreak,
        fallbackTotalHasanat: fallbackTotalHasanat,
        fallbackHabitStreaks: fallbackHabitStreaks,
      );
    } catch (e) {
      debugPrint('PrayerSyncCoordinator._evaluateBadges error: $e');
      return const [];
    }
  }

  static void _showFeedbackSnackBar(
    BuildContext context, {
    required PrayerName prayer,
    required PrayerStatus status,
    required bool wasCleared,
    required bool reachedFullDay,
  }) {
    final p = context.sohba;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final Color accent;
    final IconData icon;
    final String title;
    final String? subtitle;

    if (wasCleared) {
      accent = p.textSecondary;
      icon = Icons.undo_rounded;
      title = 'تم إلغاء تسجيل صلاة ${prayer.arabicName}';
      subtitle = null;
    } else if (status == PrayerStatus.missed) {
      accent = p.missed;
      icon = Icons.info_outline_rounded;
      title = 'تم تسجيل صلاة ${prayer.arabicName} كفائتة';
      subtitle = null;
    } else if (reachedFullDay) {
      accent = p.goldBright;
      icon = Icons.auto_awesome_rounded;
      title = 'ما شاء الله! اكتملت صلواتك الخمس اليوم (+${status.hasanat} حسنة)';
      subtitle = '${prayer.arabicName} • ${status.arabicLabel}';
    } else {
      accent = status.themedColor(p);
      icon = Icons.auto_awesome_rounded;
      title = '+${status.hasanat} حسنة — تقبّل الله';
      subtitle = '${prayer.arabicName} • ${status.arabicLabel}';
    }

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2200),
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.sheetSurface,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: accent.withValues(alpha: 0.55), width: 1.2),
          ),
          content: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.16),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.caption.copyWith(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: AppText.label.copyWith(
                          color: p.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    final p = context.sohba;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2200),
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.sheetSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: p.error.withValues(alpha: 0.5)),
          ),
          content: Row(
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: p.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: AppText.caption.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  static Future<void> _safeCall(
    String label,
    Future<void> Function() task,
  ) async {
    try {
      await task();
    } catch (e) {
      debugPrint('PrayerSyncCoordinator.$label error: $e');
    }
  }

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
