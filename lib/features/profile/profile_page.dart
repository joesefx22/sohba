import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/animated_number.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/admin/admin_alerts_page.dart';
import 'package:sohba/features/admin/admin_dashboard_page.dart';
import 'package:sohba/features/admin/admin_lessons_page.dart';
import 'package:sohba/features/admin/org_management_page.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lessons/daily_lesson_page.dart';
import 'package:sohba/features/sohba/group_provider.dart';
import 'package:sohba/features/sohba/leaderboard_provider.dart';

import 'ledger_page.dart';
import 'settings_page.dart';

class ProfilePage extends StatelessWidget {
  final bool embedded;
  const ProfilePage({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final auth = context.watch<AuthProvider>();
    final streak = context.watch<StreakProvider>();
    final badges = context.watch<BadgeProvider>();
    final group = context.watch<GroupProvider>();

    final profile = auth.profile ?? {};
    final hasanat = ((profile['total_hasanat'] ?? 0) as num).toInt();
    final sayyiat =
        ((profile['total_sayyiat_unrepented'] ?? 0) as num).toInt();
    final avatarUrl = profile['avatar_url'] as String?;
    final initial = auth.displayName.isNotEmpty
        ? auth.displayName.characters.first
        : 'ص';
    final mintAccent = p.isDark ? p.mint : p.emerald;
    final groupId = (group.group?['id'] as String?) ?? auth.currentGroupId;
    final orgId = group.managedOrgId ?? group.organization?.id;
    final groupName = (group.group?['name'] as String?)?.trim();
    final orgName = group.org.name.trim();
    final subtitleLabel = [
      if (groupName != null && groupName.isNotEmpty) groupName,
      if (orgName.isNotEmpty) orgName,
    ].join(' • ');

    final isSystemAdmin = auth.isSystemAdmin;
    final isOrgAdmin = group.isOrgAdmin;
    final isGroupAdmin = group.isGroupAdmin;
    final hasAnyAdminRole = isSystemAdmin || isOrgAdmin || isGroupAdmin;

    final roleBadge = isSystemAdmin
        ? 'مدير النظام'
        : isOrgAdmin
            ? 'مشرف الجهة'
            : 'مشرف ${group.org.groupSingular}';

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _ProfileHero(
          name: auth.displayName,
          groupName: subtitleLabel.isEmpty ? null : subtitleLabel,
          avatarUrl: avatarUrl,
          initial: initial,
          hasanat: hasanat,
          sayyiat: sayyiat,
          streak: streak.currentStreak,
          unlockedBadges: badges.unlockedCount,
          totalBadges: badges.totalCount,
        ),
        const SizedBox(height: 22),
        _item(
          context,
          Icons.headphones_rounded,
          'دروس اليوم',
          p.iman,
          () => _push(context, const DailyLessonPage()),
        ),
        _item(
          context,
          Icons.receipt_long_rounded,
          'سجل رصيدي',
          mintAccent,
          () => _push(context, const LedgerPage()),
        ),
        _item(
          context,
          Icons.settings_rounded,
          'الإعدادات',
          mintAccent,
          () => _push(context, const SettingsPage()),
        ),
        if (hasAnyAdminRole) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Icon(Icons.shield_rounded, color: p.goldBright, size: 16),
                const SizedBox(width: 6),
                Text(
                  'أدوات الإدارة',
                  style: AppText.caption.copyWith(
                    color: p.goldBright,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.gold.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    roleBadge,
                    style: AppText.label.copyWith(
                      color: p.goldBright,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (isSystemAdmin)
            _item(
              context,
              Icons.apartment_rounded,
              'إدارة الجهات والفصول',
              p.gold,
              () => _push(context, const OrgManagementPage()),
            )
          else if (isOrgAdmin)
            _item(
              context,
              Icons.groups_rounded,
              'إدارة الفصول والفرق',
              p.gold,
              () => _push(context, const OrgManagementPage()),
            ),
          _item(
            context,
            Icons.admin_panel_settings_rounded,
            'لوحة الإدارة',
            p.gold,
            () => _push(context, const AdminDashboardPage()),
          ),
          if (isSystemAdmin || isOrgAdmin)
            _item(
              context,
              Icons.play_lesson_rounded,
              'إدارة الدروس',
              p.gold,
              () => _push(context, const AdminLessonsPage()),
            ),
          _item(
            context,
            Icons.notification_important_rounded,
            'حالات تحتاج متابعة',
            p.warning,
            () {
              if (isSystemAdmin) {
                _push(context, AdminAlertsPage(organizationId: orgId));
                return;
              }
              if (isOrgAdmin && orgId != null && orgId.isNotEmpty) {
                _push(context, AdminAlertsPage(organizationId: orgId));
                return;
              }
              if (groupId == null || groupId.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'لست منضمًا إلى ${group.org.groupSingularBare} حاليًا',
                    ),
                  ),
                );
                return;
              }
              _push(context, AdminAlertsPage(groupId: groupId));
            },
          ),
        ],
        const SizedBox(height: 8),
        _item(context, Icons.logout_rounded, 'تسجيل الخروج', p.error, () async {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('تسجيل الخروج؟'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text('خروج', style: TextStyle(color: p.error)),
                ),
              ],
            ),
          );
          if (confirm == true && context.mounted) {
            final groupProvider = context.read<GroupProvider>();
            final leaderboardProvider = context.read<LeaderboardProvider>();
            await auth.signOut();
            groupProvider.reset();
            leaderboardProvider.clear();
            if (context.mounted) {
              Navigator.of(context).pushNamedAndRemoveUntil(
                '/splash',
                (_) => false,
              );
            }
          }
        }),
      ],
    );

    if (embedded) return body;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('حسابي'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: body,
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    Color color,
    VoidCallback onTap,
  ) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: color,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          title,
          style: AppText.body.copyWith(
            color: p.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        trailing: Icon(Icons.chevron_left, color: p.textSecondary),
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.name,
    required this.groupName,
    required this.avatarUrl,
    required this.initial,
    required this.hasanat,
    required this.sayyiat,
    required this.streak,
    required this.unlockedBadges,
    required this.totalBadges,
  });

  final String name;
  final String? groupName;
  final String? avatarUrl;
  final String initial;
  final int hasanat;
  final int sayyiat;
  final int streak;
  final int unlockedBadges;
  final int totalBadges;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final goodColor = p.isDark ? p.mint : p.emerald;

    return SohbaCard.featured(
      accent: p.gold,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: p.goldGradient,
              boxShadow: [
                BoxShadow(
                  color: p.gold.withValues(alpha: p.isDark ? 0.40 : 0.25),
                  blurRadius: 20,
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
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: AppText.heading.copyWith(
              color: p.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (groupName != null && groupName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 20, height: 1, color: p.gold),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    groupName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: p.goldBright,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(width: 20, height: 1, color: p.gold),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  Icons.eco_rounded,
                  hasanat,
                  'حسنات',
                  goodColor,
                ),
              ),
              _divider(p),
              Expanded(
                child: _stat(
                  context,
                  Icons.remove_circle_outline,
                  sayyiat,
                  'سيئات',
                  p.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  Icons.local_fire_department_rounded,
                  streak,
                  'مواصلة',
                  p.streak,
                ),
              ),
              _divider(p),
              Expanded(
                child: _stat(
                  context,
                  Icons.emoji_events_rounded,
                  unlockedBadges,
                  'ميداليات',
                  p.iman,
                  suffix: '/$totalBadges',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context,
    IconData icon,
    int value,
    String label,
    Color color, {
    String suffix = '',
  }) {
    final p = context.sohba;
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        AnimatedNumber(
          value: value,
          decimals: 0,
          suffix: suffix,
          style: AppText.numberSmall.copyWith(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppText.caption.copyWith(
            fontSize: 11,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _divider(SohbaPalette p) => Container(
        width: 1,
        height: 48,
        color: p.border,
      );
}
