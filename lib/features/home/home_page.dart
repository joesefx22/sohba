import 'dart:async';

import 'package:flutter/material.dart' hide Badge;
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/animated_number.dart';
import 'package:sohba/core/widgets/press_scale.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/habit_streak_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'package:sohba/features/achievements/widgets/badge_detail_sheet.dart';
import 'package:sohba/features/achievements/widgets/islamic_medal_widget.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lessons/daily_lesson_page.dart';
import 'package:sohba/features/lessons/daily_lesson_provider.dart';
import 'package:sohba/features/prayer/prayer_engine.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';
import 'package:sohba/features/prayer/prayer_sync_coordinator.dart';
import 'package:sohba/features/prayer/widgets/prayer_flower.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onSwitchTab,
  });

  final void Function(int tabIndex, {int? subTab}) onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final auth = context.watch<AuthProvider>();
    final prayer = context.watch<PrayerProvider>();
    final streak = context.watch<StreakProvider>();
    final lesson = context.watch<DailyLessonProvider>();
    final badges = context.watch<BadgeProvider>();
    final habits = context.watch<HabitStreakProvider>();
    final titles = context.watch<TitleProvider>();

    final profile = auth.profile;
    final hasanat = ((profile?['total_hasanat'] ?? 0) as num).toInt();
    final sayyiat =
        ((profile?['total_sayyiat_unrepented'] ?? 0) as num).toInt();

    return RefreshIndicator(
      color: p.isDark ? p.gold : p.emerald,
      backgroundColor: p.sheetSurface,
      onRefresh: () async {
        final user = auth.user;
        if (user == null) return;
        await Future.wait([
          prayer.load(),
          streak.loadForUser(user.id),
          habits.loadForUser(user.id),
          badges.loadForUser(user.id),
          lesson.loadForUser(user.id),
          titles.loadForUser(user.id),
          auth.refreshProfile(),
        ]);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 28),
        children: [
          SohbaEntrance(
            key: const ValueKey('home_hero'),
            index: 0,
            slideOffset: 8,
            child: _HeroProfile(
              name: auth.displayName,
              title: titles.activeTitle?.nameAr,
              avatarUrl: profile?['avatar_url'] as String?,
              hasanat: hasanat,
              sayyiat: sayyiat,
              streak: streak.currentStreak,
            ),
          ),
          const SizedBox(height: 18),
          SohbaEntrance(
            key: const ValueKey('home_smart_now'),
            index: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _SmartNowCard(
                prayer: prayer,
                onRecord: (pr, status) => _record(context, pr, status),
                onOpen: () => onSwitchTab(1, subTab: 0),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SohbaEntrance(
            key: const ValueKey('home_today_prayers'),
            index: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _TodayPrayersCard(
                prayer: prayer,
                onTap: () => onSwitchTab(1, subTab: 0),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SohbaEntrance(
            key: const ValueKey('home_quick_actions'),
            index: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _QuickActions(
                onPrayer: () => onSwitchTab(1, subTab: 0),
                onQiyam: () => onSwitchTab(1, subTab: 1),
                onSohba: () => onSwitchTab(2, subTab: 0),
                onDailyLesson: () => _push(context, const DailyLessonPage()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SohbaEntrance(
            key: const ValueKey('home_streak'),
            index: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _StreakAchievementCard(
                current: streak.currentStreak,
                next: streak.nextMilestone,
                progress: streak.progressToNextMilestone,
                unlockedBadges: badges.unlockedIds.length,
                totalBadges: badges.allBadges.length,
                onTap: () => onSwitchTab(3, subTab: 0),
              ),
            ),
          ),
          SohbaEntrance(
            key: const ValueKey('home_habits'),
            index: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: _FocusedStreaksCard(
                streak: streak,
                habits: habits,
                onTap: () => onSwitchTab(3, subTab: 2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SohbaEntrance(
            key: const ValueKey('home_next_badge'),
            index: 5,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _NextAchievementCard(
                badges: badges,
                onOpenDetail: (badge) =>
                    BadgeDetailSheet.show(context, badge: badge),
                onViewAll: () => onSwitchTab(3, subTab: 0),
              ),
            ),
          ),
          if (lesson.lesson != null)
            SohbaEntrance(
              key: const ValueKey('home_lesson'),
              index: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: _LessonCard(
                  title: lesson.lesson!.title,
                  duration: lesson.lesson!.durationLabel,
                  onTap: () => _push(context, const DailyLessonPage()),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  static Future<void> _record(
    BuildContext context,
    PrayerName prayer,
    PrayerStatus status,
  ) async {
    final prayerProvider = context.read<PrayerProvider>();
    await PrayerSyncCoordinator.recordPrayer(
      context: context,
      prayer: prayer,
      status: status,
      targetDate: prayerProvider.todayDate,
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Hero profile — flexible layout (no fragile fixed outer height)
// ─────────────────────────────────────────────────────────────
class _HeroProfile extends StatelessWidget {
  const _HeroProfile({
    required this.name,
    required this.title,
    required this.avatarUrl,
    required this.hasanat,
    required this.sayyiat,
    required this.streak,
  });

  final String name;
  final String? title;
  final String? avatarUrl;
  final int hasanat;
  final int sayyiat;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final darkTokens = SohbaPalette.dark;
    final initial = name.isNotEmpty ? name.characters.first : 'ص';
    final goodColor = p.isDark ? p.mint : p.emerald;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Decorative mosque backdrop anchored to top
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 230,
          child: ClipRRect(
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(34)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/sohba/hero_mosque.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (_, _, _) => const _MosqueFallback(),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        darkTokens.backgroundGradientTop
                            .withValues(alpha: 0.27),
                        darkTokens.background.withValues(alpha: 0.44),
                        p.background,
                      ],
                      stops: const [0, 0.56, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 18,
                  right: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'صحبة',
                        style: TextStyle(
                          color: darkTokens.goldBright,
                          fontSize: 34,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          shadows: [
                            Shadow(
                              color: darkTokens.gold.withValues(alpha: 0.67),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Sohba',
                        style: TextStyle(
                          color: darkTokens.gold,
                          fontSize: 16,
                          letterSpacing: 1.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Foreground profile card + overlapping avatar drive natural height
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 134, 18, 0),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 46),
                child: SohbaCard.featured(
                  accent: p.gold,
                  borderRadius: 28,
                  padding: const EdgeInsets.fromLTRB(20, 58, 20, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.heading.copyWith(
                          color: p.textPrimary,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (title != null && title!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(width: 28, height: 1, color: p.gold),
                            const SizedBox(width: 9),
                            Flexible(
                              child: Text(
                                title!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(
                                  color: p.goldBright,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Container(width: 28, height: 1, color: p.gold),
                          ],
                        ),
                      ] else
                        const SizedBox(height: 6),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroStat(
                              icon: Icons.eco_rounded,
                              value: hasanat,
                              label: 'حسنات',
                              color: goodColor,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 50,
                            color: p.border,
                          ),
                          Expanded(
                            child: _HeroStat(
                              icon: Icons.remove_circle_outline,
                              value: sayyiat,
                              label: 'سيئات',
                              color: p.error,
                            ),
                          ),
                        ],
                      ),
                      if (streak > 0) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              color: p.streak,
                              size: 17,
                            ),
                            const SizedBox(width: 4),
                            AnimatedNumber(
                              value: streak,
                              decimals: 0,
                              suffix: ' يوم متواصل',
                              style: AppText.caption.copyWith(
                                color: p.goldBright,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                width: 92,
                height: 92,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: p.goldGradient,
                  boxShadow: [
                    BoxShadow(
                      color: p.gold.withValues(alpha: p.isDark ? 0.45 : 0.28),
                      blurRadius: 22,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  backgroundColor: p.surfaceElevated,
                  backgroundImage: avatarUrl != null && avatarUrl!.isNotEmpty
                      ? NetworkImage(avatarUrl!)
                      : null,
                  child: avatarUrl == null || avatarUrl!.isEmpty
                      ? Text(
                          initial,
                          style: AppText.heading.copyWith(
                            color: p.textPrimary,
                            fontSize: 40,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 4),
        AnimatedNumber(
          value: value,
          decimals: 0,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.numberSmall.copyWith(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: AppText.caption.copyWith(
            fontSize: 12,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MosqueFallback extends StatelessWidget {
  const _MosqueFallback();

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final dark = SohbaPalette.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            dark.surfaceElevated,
            dark.emerald.withValues(alpha: 0.45),
            dark.backgroundGradientTop,
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 32,
            left: 60,
            child: Icon(
              Icons.nightlight_round,
              size: 55,
              color: dark.goldBright.withValues(alpha: 0.8),
            ),
          ),
          Center(
            child: Icon(
              Icons.mosque_rounded,
              size: 148,
              color: dark.gold.withValues(alpha: 0.53),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, p.background],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Smart Now Card — active pending prayer offers all 3 positive
// quick-record buttons: مسجد (+50), جماعة (+27), منفردًا (+1)
// ─────────────────────────────────────────────────────────────
class _SmartNowCard extends StatefulWidget {
  const _SmartNowCard({
    required this.prayer,
    required this.onRecord,
    required this.onOpen,
  });

  final PrayerProvider prayer;
  final Future<void> Function(PrayerName, PrayerStatus) onRecord;
  final VoidCallback onOpen;

  @override
  State<_SmartNowCard> createState() => _SmartNowCardState();
}

class _SmartNowCardState extends State<_SmartNowCard> {
  Timer? _timer;
  bool _recording = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _handleRecord(PrayerName prayer, PrayerStatus status) async {
    if (_recording) return;
    setState(() => _recording = true);
    try {
      await widget.onRecord(prayer, status);
    } finally {
      if (mounted) setState(() => _recording = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = PrayerEngine.currentOrNext(
      date: widget.prayer.todayDate,
      statuses: widget.prayer.todayStatuses,
      now: now,
    );

    if (current.status == PrayerStatus.pending) {
      return _prayerCard(
        context: context,
        prayer: current.prayer,
        at: current.at,
        isCurrent: true,
        now: now,
      );
    }
    if (current.status == PrayerStatus.upcoming) {
      return _prayerCard(
        context: context,
        prayer: current.prayer,
        at: current.at,
        isCurrent: false,
        now: now,
      );
    }
    return _fallbackCard(context);
  }

  Widget _prayerCard({
    required BuildContext context,
    required PrayerName prayer,
    required DateTime at,
    required bool isCurrent,
    required DateTime now,
  }) {
    final p = context.sohba;
    final dark = SohbaPalette.dark;
    final label = isCurrent ? 'الصلاة الآن' : 'الصلاة القادمة';
    final timeLabel = isCurrent
        ? 'وقت الأداء — سجّلها الآن'
        : _formatRemaining(at.difference(now));

    return SohbaCard.featured(
      accent: p.gold,
      showRibbon: false,
      borderRadius: 26,
      padding: EdgeInsets.zero,
      onTap: widget.onOpen,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              child: Transform.scale(
                scale: 1.06,
                child: Image.asset(
                  'assets/images/sohba/prayers/${prayer.name}.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _PrayerFallback(),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    dark.backgroundGradientTop.withValues(alpha: 0.87),
                    dark.backgroundGradientBottom.withValues(alpha: 0.62),
                    dark.backgroundGradientTop.withValues(alpha: 0.93),
                  ],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: isCurrent ? 204 : 156),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          style: AppText.caption.copyWith(
                            color: dark.goldBright,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.access_time_rounded,
                        color: dark.goldBright,
                        size: 18,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      Text(
                        prayer.arabicName,
                        style: AppText.heading.copyWith(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          _formatTime(at),
                          style: AppText.body.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeLabel,
                    style: AppText.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 13,
                    ),
                  ),
                  if (isCurrent) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _actionButton(
                            label: 'مسجد',
                            points: '+50',
                            color: dark.mint,
                            onTap: () => _handleRecord(
                              prayer,
                              PrayerStatus.mosque,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _actionButton(
                            label: 'جماعة',
                            points: '+27',
                            color: dark.congregation,
                            onTap: () => _handleRecord(
                              prayer,
                              PrayerStatus.congregation,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _actionButton(
                            label: 'منفردًا',
                            points: '+1',
                            color: dark.individual,
                            onTap: () => _handleRecord(
                              prayer,
                              PrayerStatus.individual,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required String points,
    required Color color,
    required VoidCallback onTap,
  }) {
    return PressScale(
      onTap: _recording ? null : onTap,
      child: AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: _recording ? 0.65 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.65)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: color,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                points,
                style: AppText.label.copyWith(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackCard(BuildContext context) {
    final p = context.sohba;
    final goodColor = p.isDark ? p.mint : p.emerald;

    return SohbaCard.accent(
      accent: p.emerald,
      padding: const EdgeInsets.all(18),
      onTap: widget.onOpen,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.emerald.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.check_circle, color: goodColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الحمد لله',
                  style: AppText.section.copyWith(
                    color: p.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'كل الصلوات مكتملة — استمر على الخير',
                  style: AppText.caption.copyWith(
                    fontSize: 12,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatRemaining(Duration diff) {
    if (diff.isNegative) return 'الآن';
    if (diff.inHours > 0) {
      return 'باقي ${diff.inHours} س ${diff.inMinutes % 60} د';
    }
    return 'باقي ${diff.inMinutes} دقيقة';
  }

  String _formatTime(DateTime value) {
    final h = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final m = value.minute.toString().padLeft(2, '0');
    final suffix = value.hour >= 12 ? 'م' : 'ص';
    return '$h:$m $suffix';
  }
}

class _PrayerFallback extends StatelessWidget {
  const _PrayerFallback();

  @override
  Widget build(BuildContext context) {
    final dark = SohbaPalette.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            dark.surfaceElevated,
            dark.surface,
            dark.backgroundGradientTop,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Icon(
          Icons.mosque_rounded,
          size: 110,
          color: dark.goldBright.withValues(alpha: 0.33),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Compact Today's Prayer Flower Summary Card -> Tab 1 (العبادات)
// ─────────────────────────────────────────────────────────────
class _TodayPrayersCard extends StatelessWidget {
  const _TodayPrayersCard({
    required this.prayer,
    required this.onTap,
  });

  final PrayerProvider prayer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final goodColor = p.isDark ? p.mint : p.emerald;
    final todayStatuses = prayer.todayStatuses;
    final recordedCount = prayer.todayRecordedCount;

    return PressScale(
      onTap: onTap,
      child: SohbaCard.accent(
        accent: p.emerald,
        borderRadius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            PrayerFlowerWidget(
              statuses: todayStatuses,
              size: 78,
              date: prayer.todayDate,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'صلوات اليوم',
                        style: AppText.section.copyWith(
                          color: p.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: p.emerald.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$recordedCount / 5',
                          style: AppText.caption.copyWith(
                            color: goodColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      value: recordedCount / 5,
                      minHeight: 7,
                      backgroundColor: p.progressTrack,
                      valueColor: AlwaysStoppedAnimation(goodColor),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.stars_rounded, size: 15, color: p.gold),
                      const SizedBox(width: 5),
                      Expanded(
                        child: AnimatedNumber(
                          value: prayer.todayHasanat,
                          decimals: 0,
                          suffix: ' / 250 حسنة اليوم',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: p.goldBright,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_left_rounded, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Quick actions — 4 concise, non-redundant shortcuts (2×2 grid)
// ─────────────────────────────────────────────────────────────
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onPrayer,
    required this.onQiyam,
    required this.onSohba,
    required this.onDailyLesson,
  });

  final VoidCallback onPrayer;
  final VoidCallback onQiyam;
  final VoidCallback onSohba;
  final VoidCallback onDailyLesson;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final items = <_ActionData>[
      _ActionData('الصلاة', Icons.mosque_rounded, p.emerald, onPrayer),
      _ActionData('القيام', Icons.nightlight_round, p.iman, onQiyam),
      _ActionData('الصحبة', Icons.groups_rounded, p.gold, onSohba),
      _ActionData(
        'دروس اليوم',
        Icons.headphones_rounded,
        p.congregation,
        onDailyLesson,
      ),
    ];

    Widget row(List<_ActionData> chunk) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < chunk.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _tile(context, chunk[i])),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        row(items.sublist(0, 2)),
        const SizedBox(height: 10),
        row(items.sublist(2, 4)),
      ],
    );
  }

  Widget _tile(BuildContext context, _ActionData item) {
    final p = context.sohba;
    return PressScale(
      onTap: item.onTap,
      child: SohbaCard.accent(
        accent: item.color,
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: p.isDark ? 0.16 : 0.11),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                item.icon,
                color: p.isDark ? p.goldBright : item.color,
                size: 23,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: p.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: p.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionData {
  const _ActionData(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _StreakAchievementCard extends StatelessWidget {
  const _StreakAchievementCard({
    required this.current,
    required this.next,
    required this.progress,
    required this.unlockedBadges,
    required this.totalBadges,
    required this.onTap,
  });

  final int current;
  final int? next;
  final double progress;
  final int unlockedBadges;
  final int totalBadges;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final target = next ?? current;

    return PressScale(
      onTap: onTap,
      child: SohbaCard.featured(
        accent: p.gold,
        borderRadius: 26,
        padding: const EdgeInsets.fromLTRB(17, 16, 17, 15),
        child: Row(
          children: [
            SizedBox(
              width: 104,
              height: 118,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 98,
                    height: 98,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          p.gold.withValues(alpha: p.isDark ? 0.32 : 0.20),
                          p.gold.withValues(alpha: 0.05),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  Icon(
                    Icons.military_tech_rounded,
                    size: 82,
                    color: p.gold,
                  ),
                  Positioned(
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.gold,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: AnimatedNumber(
                        value: current,
                        decimals: 0,
                        style: AppText.caption.copyWith(
                          color: p.textOnAccent,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Text(
                          'إنجازاتك',
                          overflow: TextOverflow.ellipsis,
                          style: AppText.section.copyWith(
                            color: p.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Icon(Icons.emoji_events_rounded, color: p.gold, size: 22),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedNumber(
                    value: current,
                    decimals: 0,
                    suffix: ' يومًا متتاليًا',
                    style: AppText.section.copyWith(
                      color: p.goldBright,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0, 1),
                      minHeight: 9,
                      backgroundColor: p.progressTrack,
                      valueColor: AlwaysStoppedAnimation(p.gold),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    next == null
                        ? 'وصلت إلى أعلى سلسلة متاحة'
                        : '$current / $target يوم',
                    style: AppText.caption.copyWith(
                      fontSize: 11,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$unlockedBadges من $totalBadges ميدالية مفتوحة',
                    style: AppText.label.copyWith(
                      color: p.goldBright,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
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
}

class _FocusedStreaksCard extends StatelessWidget {
  const _FocusedStreaksCard({
    required this.streak,
    required this.habits,
    required this.onTap,
  });

  final StreakProvider streak;
  final HabitStreakProvider habits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final allFiveCurrent = streak.allFiveStreak > 0
        ? streak.allFiveStreak
        : habits.allFiveStreak.currentStreak;
    final allFiveLongest =
        streak.longestAllFiveStreak > habits.allFiveStreak.longestStreak
            ? streak.longestAllFiveStreak
            : habits.allFiveStreak.longestStreak;

    final fajrCurrent = streak.fajrStreak > 0
        ? streak.fajrStreak
        : habits.fajrStreak.currentStreak;
    final fajrLongest =
        streak.longestFajrStreak > habits.fajrStreak.longestStreak
            ? streak.longestFajrStreak
            : habits.fajrStreak.longestStreak;

    return PressScale(
      onTap: onTap,
      child: SohbaCard.accent(
        accent: p.emerald,
        borderRadius: 22,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: p.streak,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'سلاسل الالتزام',
                    style: AppText.section.copyWith(
                      color: p.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_left_rounded,
                  size: 18,
                  color: p.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _streakTile(
                    context: context,
                    icon: Icons.mosque_rounded,
                    title: 'الصلوات الخمس',
                    current: allFiveCurrent,
                    longest: allFiveLongest,
                    accent: p.streak,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _streakTile(
                    context: context,
                    icon: Icons.wb_twilight_rounded,
                    title: 'صلاة الفجر',
                    current: fajrCurrent,
                    longest: fajrLongest,
                    accent: p.prayerFajr,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _streakTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required int current,
    required int longest,
    required Color accent,
  }) {
    final p = context.sohba;
    final active = current > 0;
    final color = active ? accent : p.textSecondary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active ? accent.withValues(alpha: 0.35) : p.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: p.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              AnimatedNumber(
                value: current,
                decimals: 0,
                style: AppText.numberSmall.copyWith(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'يوم',
                style: AppText.label.copyWith(
                  color: p.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'الأطول: $longest يوم',
            style: AppText.label.copyWith(
              color: p.textSecondary,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextAchievementCard extends StatelessWidget {
  const _NextAchievementCard({
    required this.badges,
    required this.onOpenDetail,
    required this.onViewAll,
  });

  final BadgeProvider badges;
  final void Function(Badge badge) onOpenDetail;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

    if (badges.allBadges.isEmpty && badges.loading) {
      return const SizedBox.shrink();
    }

    final next = badges.closestLockedBadge;
    if (next == null) {
      if (badges.allBadges.isEmpty) return const SizedBox.shrink();
      return PressScale(
        onTap: onViewAll,
        child: SohbaCard.accent(
          accent: p.gold,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.emoji_events, color: p.goldBright, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'فتحت كل الميداليات — ما شاء الله',
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.textSecondary),
            ],
          ),
        ),
      );
    }

    final progress = badges.progressFor(next);
    final tierColor = next.tier.themedColor(p);
    final percent = (progress.ratio * 100).round();

    return PressScale(
      onTap: () => onOpenDetail(next),
      child: SohbaCard.accent(
        accent: tierColor,
        borderRadius: 22,
        padding: const EdgeInsets.all(16),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events_rounded, color: p.goldBright, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'إنجازك القادم',
                  style: AppText.section.copyWith(
                    color: p.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onViewAll,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'عرض الكل',
                        style: AppText.caption.copyWith(
                          color: p.isDark ? p.goldBright : p.emerald,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 16,
                        color: p.isDark ? p.goldBright : p.emerald,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IslamicMedalWidget(
                icon: next.iconData,
                tierColors: next.tier.medalGradient(p),
                unlocked: false,
                progress: progress.ratio,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            next.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subtitle.copyWith(
                              color: p.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tierColor.withValues(
                              alpha: p.isDark ? 0.18 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$percent%',
                            style: AppText.label.copyWith(
                              color: tierColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      next.description,
                      style: AppText.caption.copyWith(
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 7,
              backgroundColor: p.progressTrack,
              valueColor: AlwaysStoppedAnimation(tierColor),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.progressLabel,
                  style: AppText.caption.copyWith(
                    fontSize: 11.5,
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (next.rewardHasanat > 0)
                Text(
                  '+${next.rewardHasanat} حسنة',
                  style: AppText.label.copyWith(
                    fontSize: 11,
                    color: p.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.title,
    required this.duration,
    required this.onTap,
  });

  final String title;
  final String duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return PressScale(
      onTap: onTap,
      child: SohbaCard.accent(
        accent: p.iman,
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: p.iman.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.headphones_rounded, color: p.iman, size: 25),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'درس اليوم',
                    style: AppText.caption.copyWith(
                      color: p.goldBright,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              duration,
              style: AppText.caption.copyWith(color: p.textSecondary),
            ),
            const SizedBox(width: 5),
            Icon(Icons.chevron_left, color: p.gold),
          ],
        ),
      ),
    );
  }
}
