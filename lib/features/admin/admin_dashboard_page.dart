import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/sohba/group_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final group = context.watch<GroupProvider>();
    final auth = context.watch<AuthProvider>();
    final canAccess = auth.isSystemAdmin || group.isGroupAdmin;

    if (!canAccess) {
      return GlassScaffold(
        appBar: AppBar(
          title: const Text('لوحة الإدارة'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'هذه الصفحة متاحة لمشرف المجموعة أو مدير النظام فقط',
              style: AppText.caption.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    if (!group.hasGroup) {
      return GlassScaffold(
        appBar: AppBar(
          title: const Text('لوحة الإدارة'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'لست منضمًا إلى مجموعة حاليًا',
              style: AppText.caption.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('لوحة الإدارة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _overviewCard(context, group),
          const SizedBox(height: 16),
          _statsCard(context, group),
          const SizedBox(height: 16),
          _membersList(context, group),
        ],
      ),
    );
  }

  Widget _overviewCard(BuildContext context, GroupProvider group) {
    final p = context.sohba;
    return SohbaCard.featured(
      accent: p.gold,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: p.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.groups, color: p.goldBright, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.group?['name'] ?? 'المجموعة',
                  style: AppText.section.copyWith(
                    fontSize: 20,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${group.members.length} عضو',
                  style: AppText.caption.copyWith(
                    fontSize: 13,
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

  Widget _statsCard(BuildContext context, GroupProvider group) {
    final p = context.sohba;
    final totalHasanat = group.members.fold<int>(
      0,
      (s, m) => s + (((m['profiles']?['total_hasanat'] ?? 0) as num).toInt()),
    );
    final avgHasanat =
        group.members.isEmpty ? 0 : totalHasanat / group.members.length;
    final activeStreaks = group.members
        .where((m) => (((m['profiles']?['current_streak'] ?? 0) as num) > 0))
        .length;

    return SohbaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'إحصائيات المجموعة',
            style: AppText.subtitle.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  'إجمالي الحسنات',
                  totalHasanat.toString(),
                  p.goldBright,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  context,
                  'متوسط الحسنات',
                  avgHasanat.toStringAsFixed(0),
                  p.isDark ? p.mint : p.congregation,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  'أعضاء نشطون',
                  '$activeStreaks',
                  p.streak,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(context, 'الحالة', 'نشطة', p.emerald),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color color) {
    final p = context.sohba;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppText.numberSmall.copyWith(
              fontSize: 20,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.label.copyWith(color: p.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _membersList(BuildContext context, GroupProvider group) {
    final palette = context.sohba;

    return SohbaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الأعضاء',
            style: AppText.subtitle.copyWith(color: palette.textPrimary),
          ),
          const SizedBox(height: 12),
          ...group.members.map((m) {
            final p = m['profiles'] as Map<String, dynamic>?;
            final name = (p?['name'] as String?)?.trim();
            final displayName =
                (name == null || name.isEmpty) ? 'عضو' : name;
            final streak = ((p?['current_streak'] ?? 0) as num).toInt();
            final role = m['role'] as String?;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: palette.emerald.withValues(alpha: 0.18),
                    child: Text(
                      displayName.characters.first,
                      style: AppText.caption.copyWith(
                        color: palette.isDark ? palette.mint : palette.emerald,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w500,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (role == 'admin')
                          Text(
                            'مشرف',
                            style: AppText.label.copyWith(
                              color: palette.goldBright,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.local_fire_department,
                        size: 14,
                        color: palette.streak,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: AppText.caption.copyWith(
                          color: palette.streak,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
