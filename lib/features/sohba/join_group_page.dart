import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/admin/admin_repository.dart';
import 'package:sohba/features/admin/org_management_page.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lessons/daily_lesson_provider.dart';
import 'package:sohba/features/shell/main_shell_page.dart';

import 'challenge_provider.dart';
import 'group_provider.dart';
import 'leaderboard_provider.dart';

class JoinGroupPage extends StatefulWidget {
  const JoinGroupPage({super.key});

  @override
  State<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends State<JoinGroupPage> {
  bool _loading = false;

  final _joinFormKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();

  final _createFormKey = GlobalKey<FormState>();
  final _createNameCtrl = TextEditingController();
  final _createDescCtrl = TextEditingController();
  List<OrganizationInfo> _systemOrgs = [];
  String? _selectedOrgId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrgsIfAdmin());
  }

  Future<void> _loadOrgsIfAdmin() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isSystemAdmin) return;
    try {
      final orgs = await AdminRepository().listOrganizations();
      if (!mounted) return;
      final currentOrgId = context.read<GroupProvider>().organization?.id;
      setState(() {
        _systemOrgs = orgs;
        _selectedOrgId = (currentOrgId != null &&
                orgs.any((o) => o.id == currentOrgId))
            ? currentOrgId
            : (orgs.isNotEmpty ? orgs.first.id : null);
      });
    } catch (e) {
      debugPrint('JoinGroupPage._loadOrgsIfAdmin: $e');
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _createNameCtrl.dispose();
    _createDescCtrl.dispose();
    super.dispose();
  }

  Future<void> _doJoin() async {
    if (!_joinFormKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final lessons = context.read<DailyLessonProvider>();
    final challenges = context.read<ChallengeProvider>();
    final leaderboard = context.read<LeaderboardProvider>();
    final userId = auth.user?.id;
    if (userId == null) return;

    final normalized = _codeCtrl.text.trim().toUpperCase();
    _codeCtrl.text = normalized;

    setState(() => _loading = true);
    final ok = await group.joinGroupByCode(normalized);

    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      leaderboard.clear();
      await auth.refreshProfile();
      final gid = group.group?['id'] as String?;
      // Warm org-scoped lessons & challenges in background
      lessons.loadForUser(userId);
      if (gid != null) {
        challenges.loadForGroup(gid);
      }
      if (!mounted) return;
      _goShell();
    } else {
      AppSnackbar.error(
        context,
        group.error ?? 'فشل الانضمام — تأكد من صحة الكود',
      );
    }
  }

  Future<void> _doCreate() async {
    if (!_createFormKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final lessons = context.read<DailyLessonProvider>();
    final leaderboard = context.read<LeaderboardProvider>();
    final userId = auth.user?.id;
    if (userId == null) return;

    setState(() => _loading = true);
    final ok = await group.createGroup(
      name: _createNameCtrl.text,
      userId: userId,
      description: _createDescCtrl.text.trim().isEmpty
          ? null
          : _createDescCtrl.text.trim(),
      organizationId: auth.isSystemAdmin ? _selectedOrgId : null,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      leaderboard.clear();
      await auth.refreshProfile();
      lessons.loadForUser(userId);
      if (!mounted) return;
      final code = group.joinCode;
      if (code != null && code.isNotEmpty) {
        AppSnackbar.success(context, 'تم الإنشاء بنجاح — كود الانضمام: $code');
      }
      _goShell();
    } else {
      AppSnackbar.error(
        context,
        group.error ?? 'فشل الإنشاء',
      );
    }
  }

  void _goShell() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const MainShellPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final auth = context.watch<AuthProvider>();
    final group = context.watch<GroupProvider>();
    final canCreate = auth.isSystemAdmin || group.isOrgAdmin;
    final hasOrg = group.organization != null;
    final createTabLabel = hasOrg
        ? 'إنشاء ${group.org.groupSingularBare}'
        : 'إنشاء فصل / فرقة';

    if (!canCreate) {
      return GlassScaffold(
        appBar: AppBar(
          title: const Text('الانضمام بكود الفصل / الفرقة'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: _buildJoinTab(context),
      );
    }

    return DefaultTabController(
      length: 2,
      child: GlassScaffold(
        appBar: AppBar(
          title: const Text('الانضمام أو الإنشاء'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: auth.isSystemAdmin
                  ? 'إدارة الجهات والفصول'
                  : 'إدارة الفصول والفرق',
              icon: Icon(
                Icons.apartment_rounded,
                color: p.isDark ? p.goldBright : p.emerald,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const OrgManagementPage(),
                  ),
                );
              },
            ),
          ],
          bottom: TabBar(
            indicatorColor: p.isDark ? p.gold : p.emerald,
            labelColor: p.isDark ? p.goldBright : p.emerald,
            unselectedLabelColor: p.textSecondary,
            dividerColor: p.border,
            tabs: [
              const Tab(text: 'انضمام بكود'),
              Tab(text: createTabLabel),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildJoinTab(context),
            _buildCreateTab(context, group.org),
          ],
        ),
      ),
    );
  }

  Widget _buildJoinTab(BuildContext context) {
    final p = context.sohba;
    final accent = p.isDark ? p.goldBright : p.emerald;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _joinFormKey,
          child: SohbaCard.featured(
            accent: p.gold,
            showRibbon: false,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: p.gold.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: p.gold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(Icons.key_rounded, size: 34, color: p.goldBright),
                ),
                const SizedBox(height: 16),
                Text(
                  'الانضمام بكود الفصل / الفرقة',
                  textAlign: TextAlign.center,
                  style: AppText.section.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'أدخل الكود المكوّن من 6 أحرف الذي استلمته من مشرف المدرسة أو المسجد',
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(
                    color: p.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextFormField(
                    controller: _codeCtrl,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    onFieldSubmitted: (_) => _loading ? null : _doJoin(),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                      LengthLimitingTextInputFormatter(6),
                      const _UpperCaseTextFormatter(),
                    ],
                    style: AppText.heading.copyWith(
                      fontSize: 26,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                    decoration: InputDecoration(
                      hintText: 'ABC123',
                      hintStyle: AppText.heading.copyWith(
                        fontSize: 24,
                        letterSpacing: 6,
                        color: p.textSecondary.withValues(alpha: 0.4),
                      ),
                      prefixIcon: Icon(Icons.vpn_key_outlined, color: accent),
                    ),
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) {
                        return 'أدخل كود الانضمام';
                      }
                      if (trimmed.length < 6) {
                        return 'الكود يتكوّن من 6 أحرف أو أرقام';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 24),
                AppButton.primary(
                  onPressed: _loading ? null : _doJoin,
                  label: _loading ? 'جارٍ الانضمام...' : 'انضمام',
                  icon: Icons.login_rounded,
                  expanded: true,
                  isLoading: _loading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateTab(BuildContext context, OrganizationInfo org) {
    final p = context.sohba;
    final hasOrg = org.id.isNotEmpty;
    final singular = hasOrg ? org.groupSingular : 'الفصل / الفرقة';
    final singularBare = hasOrg ? org.groupSingularBare : 'فصل / فرقة';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _createFormKey,
          child: SohbaCard.featured(
            accent: p.emerald,
            showRibbon: false,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_circle_outline_rounded, size: 54, color: p.gold),
                const SizedBox(height: 14),
                Text(
                  'إنشاء $singularBare جديد',
                  style: AppText.section.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                if (hasOrg && org.name.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    org.name,
                    style: AppText.caption.copyWith(
                      color: p.goldBright,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (_systemOrgs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedOrgId,
                    dropdownColor: p.sheetSurface,
                    decoration: const InputDecoration(
                      labelText: 'الجهة',
                      prefixIcon: Icon(Icons.apartment_rounded),
                    ),
                    items: _systemOrgs
                        .map(
                          (o) => DropdownMenuItem<String>(
                            value: o.id,
                            child: Text(o.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedOrgId = v),
                  ),
                ],
                const SizedBox(height: 22),
                TextFormField(
                  controller: _createNameCtrl,
                  decoration: InputDecoration(
                    labelText: 'اسم $singular',
                    prefixIcon: const Icon(Icons.groups_rounded),
                  ),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'أدخل اسمًا صحيحًا (حرفين على الأقل)'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _createDescCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'وصف مختصر (اختياري)',
                  ),
                ),
                const SizedBox(height: 24),
                AppButton.primary(
                  onPressed: _loading ? null : _doCreate,
                  label: _loading ? 'جارٍ الإنشاء...' : 'إنشاء وتوليد الكود',
                  icon: Icons.auto_awesome_rounded,
                  expanded: true,
                  isLoading: _loading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  const _UpperCaseTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    return newValue.copyWith(text: upper);
  }
}
