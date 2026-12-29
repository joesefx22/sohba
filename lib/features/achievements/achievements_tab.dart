import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

import 'badges_page.dart';
import 'habit_streak_provider.dart';
import 'streak_provider.dart';
import 'titles_page.dart';

class AchievementsTab extends StatefulWidget {
  const AchievementsTab({
    super.key,
    this.embedded = false,
    this.initialSubTab = 0,
  });

  final bool embedded;
  final int initialSubTab;

  @override
  State<AchievementsTab> createState() => AchievementsTabState();
}

class AchievementsTabState extends State<AchievementsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 2),
    );
  }

  void selectTab(int index) {
    final target = index.clamp(0, 2);
    if (_tabController.index != target) {
      _tabController.animateTo(target);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final tabBar = TabBar(
      controller: _tabController,
      indicatorColor: p.isDark ? p.gold : p.emerald,
      labelColor: p.isDark ? p.goldBright : p.emerald,
      unselectedLabelColor: p.textSecondary,
      dividerColor: p.border,
      tabs: const [
        Tab(text: 'الميداليات'),
        Tab(text: 'الألقاب'),
        Tab(text: 'السلاسل'),
      ],
    );

    final body = TabBarView(
      controller: _tabController,
      children: const [
        BadgesPage(embedded: true),
        TitlesPage(embedded: true),
        _StreaksListView(),
      ],
    );

    final appBar = AppBar(
      title: Text(
        'إنجازاتي',
        style: AppText.heading.copyWith(color: p.textPrimary),
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      bottom: tabBar,
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
      );
    }

    return GlassScaffold(
      appBar: appBar,
      body: body,
    );
  }
}

class _StreaksListView extends StatelessWidget {
  const _StreaksListView();

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final streak = context.watch<StreakProvider>();
    final habits = context.watch<HabitStreakProvider>();

    if (habits.loading && streak.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: p.isDark ? p.mint : p.emerald,
        ),
      );
    }

    final allFiveCurrent = streak.allFiveStreak > 0
        ? streak.allFiveStreak
        : habits.allFiveStreak.currentStreak;
    final allFiveLongest = streak.longestAllFiveStreak >
            habits.allFiveStreak.longestStreak
        ? streak.longestAllFiveStreak
        : habits.allFiveStreak.longestStreak;

    final fajrCurrent = streak.fajrStreak > 0
        ? streak.fajrStreak
        : habits.fajrStreak.currentStreak;
    final fajrLongest = streak.longestFajrStreak >
            habits.fajrStreak.longestStreak
        ? streak.longestFajrStreak
        : habits.fajrStreak.longestStreak;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: p.isDark ? p.gold : p.emerald,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سلاسل الالتزام',
                    style: AppText.section.copyWith(
                      fontSize: 16,
                      color: p.isDark ? p.goldBright : p.emerald,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'سلسلتان رئيستان لبناء الثبات اليومي على الصلاة',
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
        const SizedBox(height: 16),
        _focusedStreakCard(
          context: context,
          title: 'سلسلة الصلوات الخمس',
          subtitle: 'أيام متتالية بإتمام الصلوات الخمس في وقتها',
          icon: Icons.mosque_rounded,
          accent: p.streak,
          current: allFiveCurrent,
          longest: allFiveLongest,
        ),
        const SizedBox(height: 12),
        _focusedStreakCard(
          context: context,
          title: 'سلسلة صلاة الفجر',
          subtitle: 'أيام متتالية بأداء صلاة الفجر في وقتها',
          icon: Icons.wb_twilight_rounded,
          accent: p.prayerFajr,
          current: fajrCurrent,
          longest: fajrLongest,
        ),
      ],
    );
  }

  Widget _focusedStreakCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required int current,
    required int longest,
  }) {
    final p = context.sohba;
    final active = current > 0;
    final activeColor = active ? accent : p.textSecondary;

    return SohbaCard.featured(
      accent: active ? accent : p.border,
      showRibbon: false,
      padding: const EdgeInsets.all(18),
      borderRadius: 22,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: p.isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: activeColor.withValues(alpha: 0.38),
                  ),
                ),
                child: Icon(icon, color: activeColor, size: 25),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.subtitle.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: activeColor,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$current يوم',
                            style: AppText.numberSmall.copyWith(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: activeColor,
                            ),
                          ),
                          Text(
                            'السلسلة الحالية',
                            style: AppText.label.copyWith(
                              fontSize: 10.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: p.border,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.emoji_events_rounded,
                        color: p.gold,
                        size: 19,
                      ),
                      const SizedBox(width: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$longest يوم',
                            style: AppText.numberSmall.copyWith(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: p.goldBright,
                            ),
                          ),
                          Text(
                            'أطول سلسلة',
                            style: AppText.label.copyWith(
                              fontSize: 10.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
