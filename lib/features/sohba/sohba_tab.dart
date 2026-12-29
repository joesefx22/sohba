import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'challenges_page.dart';
import 'group_competition_page.dart';
import 'group_leaderboard_page.dart';
import 'leaderboard_page.dart';

class SohbaTab extends StatefulWidget {
  const SohbaTab({
    super.key,
    this.embedded = false,
    this.initialSubTab = 0,
  });

  final bool embedded;
  final int initialSubTab;

  @override
  State<SohbaTab> createState() => SohbaTabState();
}

class SohbaTabState extends State<SohbaTab>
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
    final auth = context.watch<AuthProvider>();
    final activeAccent = p.isDark ? p.gold : p.emerald;

    final appBar = AppBar(
      title: Text(
        'الصحبة',
        style: AppText.heading.copyWith(color: p.textPrimary),
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      actions: [
        if (auth.isSystemAdmin)
          IconButton(
            tooltip: 'منصة أوائل الفرق',
            icon: Icon(
              Icons.emoji_events_outlined,
              color: p.isDark ? p.goldBright : p.emerald,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GroupCompetitionPage(),
                ),
              );
            },
          ),
      ],
      bottom: TabBar(
        controller: _tabController,
        indicatorColor: activeAccent,
        labelColor: p.isDark ? p.goldBright : p.emerald,
        unselectedLabelColor: p.textSecondary,
        dividerColor: p.border,
        tabs: const [
          Tab(text: 'مجموعتي'),
          Tab(text: 'الترتيب'),
          Tab(text: 'التحديات'),
        ],
      ),
    );

    final body = TabBarView(
      controller: _tabController,
      children: const [
        GroupLeaderboardPage(embedded: true),
        LeaderboardPage(embedded: true),
        ChallengesPage(embedded: true),
      ],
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
