import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/sohba/group_provider.dart';

import 'admin_repository.dart';
import 'org_management_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late final AdminRepository _repo;
  List<OrgGroupSummary> _orgGroups = [];
  int _orgCount = 0;
  bool _loadingOrgStats = false;

  @override
  void initState() {
    super.initState();
    _repo = AdminRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrgOverview());
  }

  Future<void> _loadOrgOverview() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    if (!auth.isSystemAdmin && !group.isOrgAdmin) return;

    setState(() => _loadingOrgStats = true);
    try {
      final orgId = group.managedOrgId ?? group.organization?.id;
      if (auth.isSystemAdmin) {
        final orgs = await _repo.listOrganizations();
        _orgCount = orgs.length;
        final targetOrgId =
            (orgId != null && orgId.isNotEmpty)
                ? orgId
                : (orgs.isNotEmpty ? orgs.first.id : null);
        if (targetOrgId != null) {
          _orgGroups = await _repo.listOrgGroups(targetOrgId);
        }
      } else if (orgId != null && orgId.isNotEmpty) {
        _orgGroups = await _repo.listOrgGroups(orgId);
      }
    } catch (e) {
      debugPrint('AdminDashboardPage._loadOrgOverview: $e');
    } finally {
      if (mounted) setState(() => _loadingOrgStats = false);
    }
  }

  Future<void> _copyJoinCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    AppSnackbar.success(context, 'تم نسخ كود الانضمام: $code');
  }

  Future<void> _copyInvite(
    BuildContext context, {
    required OrganizationInfo org,
    required String groupName,
    required String joinCode,
  }) async {
    final text = org.buildInviteMessage(
      groupName: groupName,
      joinCode: joinCode,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    AppSnackbar.success(context, 'تم نسخ رسالة الدعوة');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final group = context.watch<GroupProvider>();
    final auth = context.watch<AuthProvider>();
    final isOrgLevel = auth.isSystemAdmin || group.isOrgAdmin;
    final canAccess = isOrgLevel || group.isGroupAdmin;
    final org = group.org;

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
              'هذه الصفحة متاحة لمشرف ${org.groupSingular} أو مشرف الجهة أو مدير النظام فقط',
              style: AppText.caption.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    if (!group.hasGroup && !isOrgLevel) {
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
              'لست منضمًا إلى ${org.groupSingularBare} حاليًا',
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
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              final uid = auth.user?.id;
              await Future.wait([
                _loadOrgOverview(),
                if (uid != null) group.loadForUser(uid),
              ]);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: p.isDark ? p.gold : p.emerald,
        backgroundColor: p.sheetSurface,
        onRefresh: () async {
          final uid = auth.user?.id;
          await Future.wait([
            _loadOrgOverview(),
            if (uid != null) group.loadForUser(uid),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.all(16),
          children: [
            if (isOrgLevel) ...[
              _orgOverviewCard(
                context,
                org: org,
                isSystemAdmin: auth.isSystemAdmin,
              ),
              const SizedBox(height: 16),
            ],
            if (group.hasGroup) ...[
              _overviewCard(context, group),
              const SizedBox(height: 16),
              _statsCard(context, group),
              const SizedBox(height: 16),
              _membersList(context, group),
            ],
          ],
        ),
      ),
    );
  }

  Widget _orgOverviewCard(
    BuildContext context, {
    required OrganizationInfo org,
    required bool isSystemAdmin,
  }) {
    final p = context.sohba;
    final totalMembers = _orgGroups.fold<int>(0, (s, g) => s + g.membersCount);

    return SohbaCard.featured(
      accent: p.emerald,
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.apartment_rounded, color: p.goldBright, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  org.name.isNotEmpty ? 'ملخص ${org.name}' : 'ملخص الجهة',
                  style: AppText.subtitle.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              if (_loadingOrgStats)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.goldBright,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (isSystemAdmin) ...[
                Expanded(
                  child: _stat(
                    context,
                    'الجهات',
                    '$_orgCount',
                    p.iman,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: _stat(
                  context,
                  org.groupPlural,
                  '${_orgGroups.length}',
                  p.goldBright,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  context,
                  'إجمالي ال${org.memberPlural}',
                  '$totalMembers',
                  p.isDark ? p.mint : p.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppButton.secondary(
            label: isSystemAdmin
                ? 'إدارة الجهات والفصول'
                : 'إدارة ${org.groupPlural} والأكواد',
            icon: Icons.tune_rounded,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const OrgManagementPage(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _overviewCard(BuildContext context, GroupProvider group) {
    final p = context.sohba;
    final org = group.org;
    final groupName =
        (group.group?['name'] as String?)?.trim() ?? org.groupSingular;
    final joinCode = group.joinCode;
    final accent = p.isDark ? p.goldBright : p.emerald;

    return SohbaCard.featured(
      accent: p.gold,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      groupName,
                      style: AppText.section.copyWith(
                        fontSize: 20,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      org.name.isNotEmpty
                          ? '${org.name} • ${group.members.length} ${org.memberLabel}'
                          : '${group.members.length} ${org.memberLabel}',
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
          if (joinCode != null && joinCode.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.key_rounded, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'كود الانضمام:',
                    style: AppText.caption.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(width: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      joinCode,
                      style: AppText.subtitle.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'نسخ الكود',
                    icon: Icon(Icons.copy_rounded, size: 18, color: accent),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyJoinCode(context, joinCode),
                  ),
                  IconButton(
                    tooltip: 'نسخ رسالة الدعوة',
                    icon: Icon(Icons.share_rounded, size: 18, color: accent),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyInvite(
                      context,
                      org: org,
                      groupName: groupName,
                      joinCode: joinCode,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statsCard(BuildContext context, GroupProvider group) {
    final p = context.sohba;
    final org = group.org;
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
            'إحصائيات ${org.groupSingular}',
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
                  '${org.memberPlural} نشطون',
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(color: p.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _membersList(BuildContext context, GroupProvider group) {
    final palette = context.sohba;
    final org = group.org;

    return SohbaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ال${org.memberPlural}',
            style: AppText.subtitle.copyWith(color: palette.textPrimary),
          ),
          const SizedBox(height: 12),
          ...group.members.map((m) {
            final p = m['profiles'] as Map<String, dynamic>?;
            final name = (p?['name'] as String?)?.trim();
            final displayName =
                (name == null || name.isEmpty) ? org.memberLabel : name;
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
