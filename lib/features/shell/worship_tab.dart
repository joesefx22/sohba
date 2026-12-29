import 'package:flutter/material.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/features/prayer/prayer_page.dart';
import 'package:sohba/features/qiyam/qiyam_gardens_page.dart';

class WorshipTab extends StatefulWidget {
  const WorshipTab({super.key, this.initialSubTab = 0});

  final int initialSubTab;

  @override
  State<WorshipTab> createState() => WorshipTabState();
}

class WorshipTabState extends State<WorshipTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 1),
    );
  }

  void selectTab(int index) {
    final target = index.clamp(0, 1);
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'العبادات',
          style: AppText.heading.copyWith(color: p.textPrimary),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: p.isDark ? p.gold : p.emerald,
          labelColor: p.isDark ? p.goldBright : p.emerald,
          unselectedLabelColor: p.textSecondary,
          dividerColor: p.border,
          tabs: const [
            Tab(text: 'الصلوات'),
            Tab(text: 'القيام والسنن'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          PrayerPage(embedded: true),
          QiyamGardensPage(embedded: true),
        ],
      ),
    );
  }
}
