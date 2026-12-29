import 'package:flutter/material.dart' hide Badge, Title;
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/title.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'islamic_medal_widget.dart';

/// Theme-aware detail sheet presenting a badge's full mission, live progress,
/// compound sub-requirements checklist, rewards, linked title, and authentic
/// Quran/Hadith source.
class BadgeDetailSheet extends StatelessWidget {
  const BadgeDetailSheet({
    super.key,
    required this.badge,
  });

  final Badge badge;

  static Future<void> show(
    BuildContext context, {
    required Badge badge,
  }) {
    final p = context.sohba;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.sheetSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => BadgeDetailSheet(badge: badge),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final badges = context.watch<BadgeProvider>();
    final titles = context.watch<TitleProvider>();

    final unlocked = badges.isUnlocked(badge.id);
    final unlockedAt = badges.unlockedAt(badge.id);
    final progress = badges.progressFor(badge);
    final tierColor = badge.tier.themedColor(p);
    final goodColor = p.isDark ? p.mint : p.emerald;

    Title? linkedTitle;
    for (final t in titles.all) {
      if (t.sourceBadgeId == badge.id) {
        linkedTitle = t;
        break;
      }
    }

    final percent = (progress.ratio * 100).round();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: p.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),

            // Hero Islamic Medal with subtle ambient glow
            Stack(
              alignment: Alignment.center,
              children: [
                if (unlocked)
                  Container(
                    width: 138,
                    height: 138,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          tierColor.withValues(alpha: p.isDark ? 0.34 : 0.24),
                          tierColor.withValues(alpha: 0.04),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                IslamicMedalWidget(
                  icon: badge.iconData,
                  tierColors: badge.tier.medalGradient(p),
                  unlocked: unlocked,
                  progress: progress.ratio,
                  size: 108,
                ),
                if (!unlocked)
                  Positioned(
                    bottom: 4,
                    left: 4,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.sheetSurface,
                        border: Border.all(color: p.border, width: 1.5),
                      ),
                      child: Icon(
                        Icons.lock_rounded,
                        size: 14,
                        color: p.gold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Badge Name
            Text(
              badge.nameAr,
              textAlign: TextAlign.center,
              style: AppText.heading.copyWith(
                fontSize: 23,
                color: p.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),

            // Status + Tier + Category Pills
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _pill(
                  context,
                  icon: unlocked
                      ? Icons.verified_rounded
                      : Icons.hourglass_bottom_rounded,
                  label: unlocked ? 'مفتوحة' : 'قيد الإنجاز • $percent%',
                  color: unlocked ? goodColor : p.gold,
                  filled: unlocked,
                ),
                _pill(
                  context,
                  icon: Icons.workspace_premium_rounded,
                  label: badge.tier.labelAr,
                  color: tierColor,
                ),
                _pill(
                  context,
                  icon: badge.category.icon,
                  label: badge.category.labelAr,
                  color: p.textSecondary,
                ),
              ],
            ),

            if (unlocked && unlockedAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'نِلْتَها بتاريخ ${_formatDate(unlockedAt)}',
                style: AppText.caption.copyWith(
                  color: p.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],

            const SizedBox(height: 18),

            // Mission & Real Animated Progress Card
            SohbaCard.accent(
              accent: unlocked ? goodColor : tierColor,
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.flag_rounded,
                        size: 18,
                        color: unlocked ? goodColor : tierColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'المهمة المطلوبة',
                        style: AppText.subtitle.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    badge.description,
                    style: AppText.body.copyWith(
                      color: p.textPrimary,
                      fontSize: 14.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress.ratio),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 10,
                        backgroundColor: p.progressTrack,
                        valueColor: AlwaysStoppedAnimation(
                          unlocked ? goodColor : tierColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          progress.progressLabel,
                          style: AppText.caption.copyWith(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Text(
                        '$percent%',
                        style: AppText.caption.copyWith(
                          color: unlocked ? goodColor : tierColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),

                  // Compound sub-requirements checklist
                  if (progress.hasSubRequirements) ...[
                    const SizedBox(height: 14),
                    Divider(color: p.border, height: 1),
                    const SizedBox(height: 12),
                    Text(
                      'شروط المهمة',
                      style: AppText.caption.copyWith(
                        color: p.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...progress.requirements.map(
                      (req) => _requirementRow(context, req),
                    ),
                  ],
                ],
              ),
            ),

            // Rewards section (+hasanat + linked Title if any)
            if (badge.rewardHasanat > 0 || linkedTitle != null) ...[
              const SizedBox(height: 12),
              SohbaCard(
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'المكافآت',
                      style: AppText.caption.copyWith(
                        color: p.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (badge.rewardHasanat > 0)
                          _rewardChip(
                            context,
                            icon: Icons.eco_rounded,
                            label: '+${badge.rewardHasanat} حسنة',
                            color: p.gold,
                          ),
                        if (linkedTitle != null)
                          _rewardChip(
                            context,
                            icon: Icons.military_tech_rounded,
                            label: 'اللقب: «${linkedTitle.nameAr}»',
                            color: p.iman,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // Authentic Hadith / Quran Source card
            if (badge.source != null && badge.source!.textAr.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sourceCard(context, badge.source!),
            ],

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(unlocked ? 'الحمد لله' : 'إغلاق'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requirementRow(
    BuildContext context,
    MissionRequirementProgress req,
  ) {
    final p = context.sohba;
    final goodColor = p.isDark ? p.mint : p.emerald;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: req.completed
                  ? goodColor.withValues(alpha: 0.16)
                  : p.subtleFill,
              border: Border.all(
                color: req.completed ? goodColor : p.border,
                width: 1.4,
              ),
            ),
            child: Icon(
              req.completed ? Icons.check_rounded : Icons.circle_outlined,
              size: req.completed ? 15 : 10,
              color: req.completed ? goodColor : p.textSecondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              req.labelAr,
              style: AppText.body.copyWith(
                fontSize: 13.5,
                color: req.completed ? p.textPrimary : p.textSecondary,
                fontWeight: req.completed ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: req.completed
                  ? goodColor.withValues(alpha: 0.14)
                  : p.subtleFill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              req.target > 1
                  ? '${req.current} / ${req.target}'
                  : (req.completed ? 'مكتمل' : '0 / 1'),
              style: AppText.label.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: req.completed ? goodColor : p.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceCard(BuildContext context, BadgeSource source) {
    final p = context.sohba;
    final accent = p.isDark ? p.gold : p.emerald;

    return SohbaCard.accent(
      accent: accent,
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded, size: 16, color: accent),
              const SizedBox(width: 6),
              Text(
                'من الفضل والأثر',
                style: AppText.caption.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              if (source.grade != null && source.grade!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    source.grade!,
                    style: AppText.label.copyWith(
                      color: accent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '«${source.textAr}»',
            style: AppText.body.copyWith(
              color: p.textPrimary,
              fontSize: 14.5,
              height: 1.65,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (source.reference.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              source.reference,
              style: AppText.caption.copyWith(
                color: p.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    bool filled = false,
  }) {
    final p = context.sohba;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: p.isDark ? 0.16 : 0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: filled ? color : color.withValues(alpha: 0.42),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: filled ? p.textOnAccent : color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppText.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: filled ? p.textOnAccent : color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rewardChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
  }) {
    final p = context.sohba;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: p.isDark ? 0.16 : 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: AppText.caption.copyWith(
                color: p.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime d) =>
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
}
