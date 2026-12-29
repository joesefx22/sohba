import 'package:flutter/material.dart' hide Badge;
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/press_scale.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/widgets/badge_detail_sheet.dart';
import 'package:sohba/features/achievements/widgets/islamic_medal_widget.dart';
import 'package:sohba/features/auth/auth_provider.dart';

enum _BadgeFilter {
  all,
  unlocked,
  nearly,
  prayer,
  streak,
  athkar,
  special,
}

class BadgesPage extends StatefulWidget {
  const BadgesPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<BadgesPage> {
  _BadgeFilter _filter = _BadgeFilter.all;

  Future<void> _refresh() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    await context.read<BadgeProvider>().loadForUser(userId);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final provider = context.watch<BadgeProvider>();

    final content = RefreshIndicator(
      color: p.isDark ? p.gold : p.emerald,
      backgroundColor: p.sheetSurface,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _headerCard(context, provider),
          const SizedBox(height: 14),
          _filterBar(context, provider),
          const SizedBox(height: 18),
          ..._buildBody(context, provider),
        ],
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: content,
      );
    }

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('الميداليات'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: content,
    );
  }

  List<Widget> _buildBody(BuildContext context, BadgeProvider provider) {
    final p = context.sohba;

    if (provider.loading && provider.allBadges.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: CircularProgressIndicator(
              color: p.isDark ? p.goldBright : p.emerald,
            ),
          ),
        ),
      ];
    }

    if (_filter == _BadgeFilter.all) {
      final sections = <Widget>[];
      for (final cat in BadgeCategory.values) {
        final list = provider.byCategory(cat);
        if (list.isEmpty) continue;
        sections.addAll([
          _sectionTitle(context, cat.labelAr, count: list.length),
          const SizedBox(height: 10),
          _badgeGrid(context, provider, list),
          const SizedBox(height: 18),
        ]);
      }
      if (sections.isEmpty) {
        return [_emptyState(context, 'لا توجد ميداليات متاحة حاليًا')];
      }
      return sections;
    }

    final List<Badge> filtered;
    final String sectionLabel;
    final String emptyMessage;

    switch (_filter) {
      case _BadgeFilter.unlocked:
        filtered = provider.unlockedBadges;
        sectionLabel = 'الميداليات المفتوحة';
        emptyMessage = 'لم تفتح ميدالية بعد — ابدأ بأقرب مهمة لك اليوم!';
        break;
      case _BadgeFilter.nearly:
        filtered = provider.nearlyUnlockedBadges;
        sectionLabel = 'أقرب المهام للإنجاز';
        emptyMessage = 'ما شاء الله! فتحت كل الميداليات المتاحة.';
        break;
      case _BadgeFilter.prayer:
        filtered = provider.byCategory(BadgeCategory.prayer);
        sectionLabel = BadgeCategory.prayer.labelAr;
        emptyMessage = 'لا توجد ميداليات في هذا القسم';
        break;
      case _BadgeFilter.streak:
        filtered = provider.byCategory(BadgeCategory.streak);
        sectionLabel = BadgeCategory.streak.labelAr;
        emptyMessage = 'لا توجد ميداليات في هذا القسم';
        break;
      case _BadgeFilter.athkar:
        filtered = provider.byCategory(BadgeCategory.athkar);
        sectionLabel = BadgeCategory.athkar.labelAr;
        emptyMessage = 'لا توجد ميداليات في هذا القسم';
        break;
      case _BadgeFilter.special:
        filtered = provider.byCategory(BadgeCategory.special);
        sectionLabel = BadgeCategory.special.labelAr;
        emptyMessage = 'لا توجد ميداليات في هذا القسم';
        break;
      case _BadgeFilter.all:
        filtered = provider.visibleBadges;
        sectionLabel = 'الكل';
        emptyMessage = 'لا توجد ميداليات';
        break;
    }

    if (filtered.isEmpty) {
      return [_emptyState(context, emptyMessage)];
    }

    return [
      _sectionTitle(context, sectionLabel, count: filtered.length),
      const SizedBox(height: 10),
      _badgeGrid(context, provider, filtered),
    ];
  }

  Widget _badgeGrid(
    BuildContext context,
    BadgeProvider provider,
    List<Badge> list,
  ) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.78,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final badge = list[i];
        final unlocked = provider.isUnlocked(badge.id);
        final progress = provider.progressFor(badge);
        return _MedalCard(
          badge: badge,
          unlocked: unlocked,
          progress: progress,
          onTap: () => BadgeDetailSheet.show(context, badge: badge),
        );
      },
    );
  }

  Widget _headerCard(BuildContext context, BadgeProvider provider) {
    final p = context.sohba;
    final heroGold = SohbaPalette.dark.goldBright;
    final pct = (provider.completionPercent * 100).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: p.heroHeaderGradient,
        borderRadius: BorderRadius.circular(24),
        border: p.isDark
            ? Border.all(color: p.gold.withValues(alpha: 0.30))
            : null,
        boxShadow: [
          BoxShadow(
            color: p.emerald.withValues(alpha: p.isDark ? 0.16 : 0.20),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.emoji_events_rounded,
                  color: heroGold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الميداليات والمهام',
                      style: AppText.section.copyWith(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${provider.unlockedCount} من ${provider.totalCount} ميدالية مفتوحة',
                      style: AppText.caption.copyWith(
                        color: Colors.white.withValues(alpha: 0.84),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$pct%',
                  style: AppText.caption.copyWith(
                    color: heroGold,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: provider.completionPercent,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: AlwaysStoppedAnimation(heroGold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterBar(BuildContext context, BadgeProvider provider) {
    final p = context.sohba;
    final items = <(_BadgeFilter, String)>[
      (_BadgeFilter.all, 'الكل'),
      (_BadgeFilter.unlocked, 'المفتوحة (${provider.unlockedCount})'),
      (_BadgeFilter.nearly, 'قريبة المنال'),
      (_BadgeFilter.prayer, BadgeCategory.prayer.labelAr),
      (_BadgeFilter.streak, BadgeCategory.streak.labelAr),
      (_BadgeFilter.athkar, BadgeCategory.athkar.labelAr),
      (_BadgeFilter.special, BadgeCategory.special.labelAr),
    ];

    final activeBg = p.isDark ? p.gold : p.emerald;

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final (filter, label) = items[index];
          final selected = _filter == filter;

          return PressScale(
            onTap: () => setState(() => _filter = filter),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              curve: AppMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? activeBg : p.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? activeBg : p.border,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: AppText.caption.copyWith(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? p.textOnAccent : p.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String label, {
    int? count,
  }) {
    final p = context.sohba;
    final accent = p.isDark ? p.gold : p.emerald;

    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AppText.section.copyWith(
              color: p.isDark ? p.goldBright : p.emerald,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (count != null)
          Text(
            '$count',
            style: AppText.caption.copyWith(
              color: p.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
      ],
    );
  }

  Widget _emptyState(BuildContext context, String message) {
    final p = context.sohba;
    return SohbaCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          Icon(
            Icons.emoji_events_outlined,
            size: 42,
            color: p.textSecondary.withValues(alpha: 0.65),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(
              color: p.textSecondary,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _MedalCard extends StatelessWidget {
  const _MedalCard({
    required this.badge,
    required this.unlocked,
    required this.progress,
    required this.onTap,
  });

  final Badge badge;
  final bool unlocked;
  final BadgeProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final tierColor = badge.tier.themedColor(p);
    final goodColor = p.isDark ? p.mint : p.emerald;

    return PressScale(
      onTap: onTap,
      child: SohbaCard(
        padding: const EdgeInsets.all(12),
        borderRadius: 20,
        tintColor: unlocked
            ? p.goldSoft.withValues(alpha: p.isDark ? 0.50 : 0.72)
            : null,
        borderColor: unlocked
            ? tierColor.withValues(alpha: p.isDark ? 0.62 : 0.52)
            : p.border,
        child: Column(
        children: [
          // Top row: Tier badge + Unlocked / Lock indicator
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: p.isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge.tier.labelAr,
                  style: AppText.label.copyWith(
                    color: tierColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (unlocked)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.emerald,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'نِلْتَه',
                    style: AppText.label.copyWith(
                      color: p.textOnAccent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: p.textSecondary.withValues(alpha: 0.7),
                ),
            ],
          ),
          const SizedBox(height: 6),

          // Rub el Hizb Islamic Medal with live radial progress ring
          IslamicMedalWidget(
            icon: badge.iconData,
            tierColors: badge.tier.medalGradient(p),
            unlocked: unlocked,
            progress: progress.ratio,
            size: 62,
          ),
          const SizedBox(height: 8),

          // Title + concise mission statement
          Text(
            badge.nameAr,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.subtitle.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: unlocked ? p.textPrimary : p.textPrimary.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Center(
              child: Text(
                badge.description,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  fontSize: 10.5,
                  height: 1.32,
                  color: p.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Bottom section: reward badge (unlocked) or real live progress bar (locked)
          if (unlocked)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: p.goldSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.gold.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_rounded, size: 13, color: goodColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      badge.rewardHasanat > 0
                          ? '+${badge.rewardHasanat} حسنة'
                          : 'مكتملة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: p.goldBright,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress.ratio,
                minHeight: 6,
                backgroundColor: p.progressTrack,
                valueColor: AlwaysStoppedAnimation(
                  progress.ratio > 0 ? tierColor : p.emerald,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    progress.progressLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(
                      fontSize: 10.5,
                      color: p.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${(progress.ratio * 100).round()}%',
                  style: AppText.label.copyWith(
                    fontSize: 10.5,
                    color: progress.ratio > 0 ? tierColor : p.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    );
  }
}
