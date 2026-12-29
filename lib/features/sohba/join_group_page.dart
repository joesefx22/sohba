import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/features/auth/auth_provider.dart';
import 'group_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/shell/main_shell_page.dart';

class JoinGroupPage extends StatefulWidget {
  const JoinGroupPage({super.key});

  @override
  State<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends State<JoinGroupPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = false;

  final _joinFormKey = GlobalKey<FormState>();
  final _joinNameCtrl = TextEditingController();

  final _createFormKey = GlobalKey<FormState>();
  final _createNameCtrl = TextEditingController();
  final _createDescCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _joinNameCtrl.dispose();
    _createNameCtrl.dispose();
    _createDescCtrl.dispose();
    super.dispose();
  }

  Future<void> _doJoin() async {
    if (!_joinFormKey.currentState!.validate()) return;
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    setState(() => _loading = true);

    final ok = await context.read<GroupProvider>().joinGroup(
          name: _joinNameCtrl.text,
          userId: userId,
        );

    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      _goShell();
    } else {
      AppSnackbar.error(
        context,
        context.read<GroupProvider>().error ?? 'فشل الانضمام',
      );
    }
  }

  Future<void> _doCreate() async {
    if (!_createFormKey.currentState!.validate()) return;
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    setState(() => _loading = true);

    final ok = await context.read<GroupProvider>().createGroup(
          name: _createNameCtrl.text,
          userId: userId,
          description:
              _createDescCtrl.text.isEmpty ? null : _createDescCtrl.text,
        );

    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      _goShell();
    } else {
      AppSnackbar.error(
        context,
        context.read<GroupProvider>().error ?? 'فشل إنشاء المجموعة',
      );
    }
  }

  void _goShell() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShellPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('المجموعة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: p.isDark ? p.gold : p.emerald,
          labelColor: p.isDark ? p.goldBright : p.emerald,
          unselectedLabelColor: p.textSecondary,
          dividerColor: p.border,
          tabs: const [
            Tab(text: 'انضمام'),
            Tab(text: 'إنشاء'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildJoinTab(context),
          _buildCreateTab(context),
        ],
      ),
    );
  }

  Widget _buildJoinTab(BuildContext context) {
    final p = context.sohba;
    return SingleChildScrollView(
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
              Icon(Icons.group_add, size: 56, color: p.gold),
              const SizedBox(height: 16),
              Text(
                'انضم إلى مجموعة',
                style: AppText.section.copyWith(
                  fontSize: 22,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _joinNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المجموعة',
                  prefixIcon: Icon(Icons.group),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'أدخل اسم المجموعة'
                    : null,
              ),
              const SizedBox(height: 24),
              AppButton.primary(
                onPressed: _loading ? null : _doJoin,
                label: _loading ? 'جارٍ الانضمام...' : 'انضم',
                expanded: true,
                isLoading: _loading,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreateTab(BuildContext context) {
    final p = context.sohba;
    return SingleChildScrollView(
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
              Icon(Icons.add_circle, size: 56, color: p.gold),
              const SizedBox(height: 16),
              Text(
                'أنشئ مجموعة جديدة',
                style: AppText.section.copyWith(
                  fontSize: 22,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _createNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المجموعة',
                  prefixIcon: Icon(Icons.group),
                ),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? '3 أحرف على الأقل'
                    : null,
              ),
              const SizedBox(height: 16),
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
                label: _loading ? 'جارٍ الإنشاء...' : 'أنشئ',
                expanded: true,
                isLoading: _loading,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
