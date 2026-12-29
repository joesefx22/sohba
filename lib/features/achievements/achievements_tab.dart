import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

import 'badges_page.dart';
import 'habit_streak_provider.dart';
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
    final habits = context.watch<HabitStreakProvider>();

    if (habits.loading) {
      return Center(
        child: CircularProgressIndicator(
          color: p.isDark ? p.mint : p.emerald,
        ),
      );
    }
    if (habits.all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'ابدأ عادة جديدة وستظهر سلسلتك هنا',
            style: AppText.body.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                color: p.isDark ? p.gold : p.emerald,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'السلاسل المتصلة',
              style: AppText.section.copyWith(
                fontSize: 15,
                color: p.isDark ? p.goldBright : p.emerald,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...habits.all.map((h) => _streakCard(context, h)),
      ],
    );
  }

  Widget _streakCard(BuildContext context, HabitStreak h) {
    final p = context.sohba;
    final active = h.currentStreak > 0;
    final color = active ? p.streak : p.textSecondary;

    return SohbaCard.accent(
      accent: active ? p.streak : p.border,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Icon(Icons.local_fire_department, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  h.labelAr,
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  'الأطول: ${h.longestStreak} يوم',
                  style: AppText.caption.copyWith(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${h.currentStreak}',
                style: AppText.numberSmall.copyWith(
                  fontSize: 22,
                  color: color,
                ),
              ),
              Text(
                'يوم',
                style: AppText.label.copyWith(
                  fontSize: 10.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
