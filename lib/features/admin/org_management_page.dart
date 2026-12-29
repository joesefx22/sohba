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

class OrgManagementPage extends StatefulWidget {
  const OrgManagementPage({super.key});

  @override
  State<OrgManagementPage> createState() => _OrgManagementPageState();
}

class _OrgManagementPageState extends State<OrgManagementPage> {
  late final AdminRepository _repo;

  List<OrganizationInfo> _organizations = [];
  OrganizationInfo? _selectedOrg;
  List<OrgGroupSummary> _groups = [];
  bool _loading = true;
  bool _loadingGroups = false;

  @override
  void initState() {
    super.initState();
    _repo = AdminRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLoad());
  }

  Future<void> _initLoad() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final isSystemAdmin = auth.isSystemAdmin;

    setState(() => _loading = true);
    try {
      if (isSystemAdmin) {
        final orgs = await _repo.listOrganizations();
        if (!mounted) return;
        OrganizationInfo? initial = _selectedOrg;
        if (initial != null) {
          initial = orgs.where((o) => o.id == initial!.id).firstOrNull;
        }
        if (initial == null && group.organization != null) {
          initial = orgs
              .where((o) => o.id == group.organization!.id)
              .firstOrNull;
        }
        initial ??= orgs.isNotEmpty ? orgs.first : null;

        setState(() {
          _organizations = orgs;
          _selectedOrg = initial;
          _loading = false;
        });

        if (initial != null) {
          await _loadGroupsForOrg(initial.id);
        }
      } else {
        // Org Admin: strictly locked to their own organization.
        final managedId = group.managedOrgId ?? group.organization?.id;
        OrganizationInfo? ownOrg = group.organization;
        if (ownOrg == null || ownOrg.id.isEmpty) {
          final orgs = await _repo.listOrganizations();
          if (managedId != null && managedId.isNotEmpty) {
            ownOrg = orgs.where((o) => o.id == managedId).firstOrNull;
          }
          ownOrg ??= orgs.isNotEmpty ? orgs.first : null;
        }
        if (!mounted) return;
        setState(() {
          _organizations = ownOrg != null ? [ownOrg] : [];
          _selectedOrg = ownOrg;
          _loading = false;
        });
        if (ownOrg != null && ownOrg.id.isNotEmpty) {
          await _loadGroupsForOrg(ownOrg.id);
        }
      }
    } catch (e) {
      debugPrint('OrgManagementPage._initLoad: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      AppSnackbar.error(context, _friendlyError(e));
    }
  }

  Future<void> _loadGroupsForOrg(String orgId) async {
    if (!mounted) return;
    setState(() => _loadingGroups = true);
    try {
      final list = await _repo.listOrgGroups(orgId);
      if (!mounted) return;
      setState(() {
        _groups = list;
        _loadingGroups = false;
      });
    } catch (e) {
      debugPrint('OrgManagementPage._loadGroupsForOrg: $e');
      if (!mounted) return;
      setState(() => _loadingGroups = false);
      AppSnackbar.error(context, _friendlyError(e));
    }
  }

  Future<void> _selectOrg(OrganizationInfo org) async {
    if (_selectedOrg?.id == org.id) return;
    setState(() {
      _selectedOrg = org;
      _groups = [];
    });
    await _loadGroupsForOrg(org.id);
  }

  Future<void> _showCreateOrgDialog() async {
    final result = await showDialog<({String name, String type})>(
      context: context,
      builder: (_) => const _CreateOrgDialog(),
    );
    if (result == null || !mounted) return;

    try {
      final created = await _repo.createOrganization(
        name: result.name,
        type: result.type,
      );
      if (!mounted) return;
      setState(() {
        _organizations = [..._organizations, created];
        _selectedOrg = created;
        _groups = [];
      });
      AppSnackbar.success(context, 'تم إنشاء «${created.name}» بنجاح');
      await _loadGroupsForOrg(created.id);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, _friendlyError(e));
    }
  }

  Future<void> _showAssignOrgAdminDialog() async {
    final org = _selectedOrg;
    if (org == null) return;

    final email = await showDialog<String>(
      context: context,
      builder: (_) => _AssignOrgAdminDialog(orgName: org.name),
    );
    if (email == null || email.trim().isEmpty || !mounted) return;

    try {
      await _repo.assignOrgAdmin(orgId: org.id, email: email.trim());
      if (!mounted) return;
      AppSnackbar.success(
        context,
        'تم تعيين $email مشرفًا على «${org.name}»',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, _friendlyError(e));
    }
  }

  Future<void> _showCreateGroupDialog() async {
    final org = _selectedOrg;
    if (org == null) return;

    final input = await showDialog<({String name, String? description})>(
      context: context,
      builder: (_) => _CreateGroupDialog(org: org),
    );
    if (input == null || !mounted) return;

    try {
      final created = await _repo.createGroupInOrg(
        name: input.name,
        description: input.description,
        orgId: org.id,
      );
      if (!mounted) return;
      AppSnackbar.success(
        context,
        'تم إنشاء ${org.groupSingular} «${created.name}» — الكود: ${created.joinCode}',
      );
      await _loadGroupsForOrg(org.id);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, _friendlyError(e));
    }
  }

  Future<void> _copyCode(OrgGroupSummary g) async {
    await Clipboard.setData(ClipboardData(text: g.joinCode));
    if (!mounted) return;
    AppSnackbar.success(context, 'تم نسخ الكود: ${g.joinCode}');
  }

  Future<void> _copyInviteMessage(OrgGroupSummary g, OrganizationInfo org) async {
    final msg = org.buildInviteMessage(
      groupName: g.name,
      joinCode: g.joinCode,
    );
    await Clipboard.setData(ClipboardData(text: msg));
    if (!mounted) return;
    AppSnackbar.success(context, 'تم نسخ رسالة الدعوة جاهزة للواتساب');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final auth = context.watch<AuthProvider>();
    final group = context.watch<GroupProvider>();
    final isSystemAdmin = auth.isSystemAdmin;
    final canAccess = isSystemAdmin || group.isOrgAdmin;

    if (!canAccess) {
      return GlassScaffold(
        appBar: AppBar(
          title: const Text('إدارة الجهة'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'هذه الصفحة متاحة لمشرف الجهة أو مدير النظام فقط',
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: p.textSecondary),
            ),
          ),
        ),
      );
    }

    final org = _selectedOrg;
    final title = isSystemAdmin
        ? 'إدارة الجهات والفصول'
        : 'إدارة الفصول والفرق';

    return GlassScaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _initLoad,
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: p.isDark ? p.goldBright : p.emerald,
              ),
            )
          : RefreshIndicator(
              color: p.isDark ? p.gold : p.emerald,
              backgroundColor: p.sheetSurface,
              onRefresh: _initLoad,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  if (isSystemAdmin) ...[
                    _systemAdminControls(context),
                    const SizedBox(height: 16),
                  ],
                  if (org == null)
                    SohbaCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.apartment_rounded,
                            size: 46,
                            color: p.goldBright,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'لا توجد جهات مسجّلة بعد',
                            style: AppText.subtitle.copyWith(
                              color: p.textPrimary,
                            ),
                          ),
                          if (isSystemAdmin) ...[
                            const SizedBox(height: 16),
                            AppButton.primary(
                              label: 'إنشاء أول جهة',
                              icon: Icons.add_business_rounded,
                              onPressed: _showCreateOrgDialog,
                            ),
                          ],
                        ],
                      ),
                    )
                  else ...[
                    _orgBannerCard(context, org, isSystemAdmin: isSystemAdmin),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 16,
                          decoration: BoxDecoration(
                            gradient: p.isDark
                                ? p.goldGradient
                                : p.primaryGradient,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${org.groupPlural} (${_groups.length})',
                            style: AppText.subtitle.copyWith(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppButton.primary(
                      label: 'إنشاء ${org.groupSingularBare} جديد',
                      icon: Icons.add_rounded,
                      onPressed: _showCreateGroupDialog,
                    ),
                    const SizedBox(height: 14),
                    if (_loadingGroups)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: p.isDark ? p.goldBright : p.emerald,
                          ),
                        ),
                      )
                    else if (_groups.isEmpty)
                      SohbaCard(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'لا توجد ${org.groupPlural} في «${org.name}» بعد — ابدأ بالإنشاء أعلاه',
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      )
                    else
                      ..._groups.map((g) => _groupCard(context, g, org)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _systemAdminControls(BuildContext context) {
    final p = context.sohba;
    final activeAccent = p.isDark ? p.gold : p.emerald;

    return SohbaCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_rounded, size: 18, color: p.goldBright),
              const SizedBox(width: 6),
              Text(
                'الجهات (${_organizations.length})',
                style: AppText.subtitle.copyWith(
                  color: p.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _showCreateOrgDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('جهة جديدة'),
              ),
            ],
          ),
          if (_organizations.isNotEmpty) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _organizations.map((o) {
                  final selected = _selectedOrg?.id == o.id;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      selected: selected,
                      onSelected: (_) => _selectOrg(o),
                      avatar: Icon(
                        _orgIcon(o.type),
                        size: 16,
                        color: selected
                            ? (p.isDark ? p.goldBright : p.emerald)
                            : p.textSecondary,
                      ),
                      label: Text(
                        o.name,
                        style: AppText.caption.copyWith(
                          color: selected
                              ? (p.isDark ? p.goldBright : p.emerald)
                              : p.textPrimary,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      selectedColor:
                          activeAccent.withValues(alpha: p.isDark ? 0.22 : 0.14),
                      backgroundColor: p.surfaceElevated,
                      side: BorderSide(
                        color: selected ? activeAccent : p.border,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _orgBannerCard(
    BuildContext context,
    OrganizationInfo org, {
    required bool isSystemAdmin,
  }) {
    final p = context.sohba;
    final totalMembers = _groups.fold<int>(0, (s, g) => s + g.membersCount);

    return SohbaCard.featured(
      accent: p.gold,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: p.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.gold.withValues(alpha: 0.35)),
                ),
                child: Icon(_orgIcon(org.type), color: p.goldBright, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      org.name,
                      style: AppText.section.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: p.emerald.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            org.typeLabel,
                            style: AppText.label.copyWith(
                              color: p.isDark ? p.mint : p.emerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${_groups.length} ${org.groupSingularBare} • $totalMembers ${org.memberLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isSystemAdmin) ...[
            const SizedBox(height: 14),
            AppButton.secondary(
              label: 'تعيين مشرف جهة بالبريد',
              icon: Icons.person_add_alt_1_rounded,
              onPressed: _showAssignOrgAdminDialog,
            ),
          ],
        ],
      ),
    );
  }

  Widget _groupCard(
    BuildContext context,
    OrgGroupSummary g,
    OrganizationInfo org,
  ) {
    final p = context.sohba;
    final accent = p.isDark ? p.goldBright : p.emerald;

    return SohbaCard.accent(
      accent: p.emerald,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.name,
                      style: AppText.subtitle.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    if ((g.description ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        g.description!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  '${g.membersCount} ${org.memberLabel}',
                  style: AppText.caption.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.key_rounded, size: 16, color: accent),
                const SizedBox(width: 8),
                Text(
                  'كود الانضمام:',
                  style: AppText.caption.copyWith(
                    color: p.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    g.joinCode,
                    style: AppText.section.copyWith(
                      color: accent,
                      fontSize: 17,
                      letterSpacing: 2.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copyCode(g),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('نسخ الكود'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _copyInviteMessage(g, org),
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: const Text('نسخ رسالة الدعوة'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _orgIcon(String type) {
    switch (type) {
      case 'school':
        return Icons.school_rounded;
      case 'mosque':
        return Icons.mosque_rounded;
      default:
        return Icons.groups_rounded;
    }
  }

  String _friendlyError(Object e) {
    final raw = e.toString();
    if (raw.startsWith('Exception: ')) {
      return raw.substring('Exception: '.length);
    }
    return raw;
  }
}

class _CreateOrgDialog extends StatefulWidget {
  const _CreateOrgDialog();

  @override
  State<_CreateOrgDialog> createState() => _CreateOrgDialogState();
}

class _CreateOrgDialogState extends State<_CreateOrgDialog> {
  final _nameCtrl = TextEditingController();
  String _type = 'school';

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, (name: name, type: _type));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return AlertDialog(
      title: const Text('إنشاء جهة جديدة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'اسم الجهة (المدرسة / المسجد)',
              prefixIcon: Icon(Icons.apartment_rounded),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _type,
            dropdownColor: p.sheetSurface,
            decoration: const InputDecoration(
              labelText: 'نوع الجهة',
              prefixIcon: Icon(Icons.category_outlined),
            ),
            items: const [
              DropdownMenuItem(value: 'school', child: Text('مدرسة (فصول)')),
              DropdownMenuItem(value: 'mosque', child: Text('مسجد (فرق)')),
              DropdownMenuItem(value: 'general', child: Text('عام (مجموعات)')),
            ],
            onChanged: (v) => setState(() => _type = v ?? 'school'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('إنشاء'),
        ),
      ],
    );
  }
}

class _AssignOrgAdminDialog extends StatefulWidget {
  const _AssignOrgAdminDialog({required this.orgName});

  final String orgName;

  @override
  State<_AssignOrgAdminDialog> createState() => _AssignOrgAdminDialogState();
}

class _AssignOrgAdminDialogState extends State<_AssignOrgAdminDialog> {
  final _emailCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) return;
    Navigator.pop(context, email);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return AlertDialog(
      title: const Text('تعيين مشرف جهة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'أدخل البريد الإلكتروني المسجّل للمستخدم المراد تعيينه مشرفًا على «${widget.orgName}».',
            style: AppText.caption.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'البريد الإلكتروني',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('تعيين'),
        ),
      ],
    );
  }
}

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog({required this.org});

  final OrganizationInfo org;

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final desc = _descCtrl.text.trim();
    Navigator.pop(
      context,
      (name: name, description: desc.isEmpty ? null : desc),
    );
  }

  @override
  Widget build(BuildContext context) {
    final org = widget.org;
    return AlertDialog(
      title: Text('إنشاء ${org.groupSingularBare} جديد'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: 'اسم ${org.groupSingular}',
              prefixIcon: const Icon(Icons.groups_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'وصف مختصر (اختياري)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('إنشاء وتوليد الكود'),
        ),
      ],
    );
  }
}
