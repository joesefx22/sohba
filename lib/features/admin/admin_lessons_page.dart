import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lessons/daily_lesson.dart';
import 'package:sohba/features/sohba/group_provider.dart';

import 'admin_repository.dart';

class AdminLessonsPage extends StatefulWidget {
  const AdminLessonsPage({super.key});

  @override
  State<AdminLessonsPage> createState() => _AdminLessonsPageState();
}

class _AdminLessonsPageState extends State<AdminLessonsPage> {
  late final AdminRepository _repo;
  List<DailyLesson> _lessons = [];
  List<OrganizationInfo> _organizations = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = AdminRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final orgId = auth.isSystemAdmin
        ? null
        : (group.managedOrgId ?? group.organization?.id);

    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        _repo.getLessons(organizationId: orgId),
        if (auth.isSystemAdmin)
          _repo.listOrganizations().catchError((_) => <OrganizationInfo>[]),
      ]);
      if (!mounted) return;
      _lessons = results[0] as List<DailyLesson>;
      if (auth.isSystemAdmin && results.length > 1) {
        _organizations = results[1] as List<OrganizationInfo>;
      }
    } catch (e) {
      debugPrint('AdminLessons.load: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final isSystemAdmin = auth.isSystemAdmin;
    final defaultOrgId = group.managedOrgId ?? group.organization?.id;

    final input = await showDialog<_NewLessonInput>(
      context: context,
      builder: (_) => _AddLessonDialog(
        isSystemAdmin: isSystemAdmin,
        organizations: _organizations,
        defaultOrgId: isSystemAdmin ? null : defaultOrgId,
        orgName: group.org.name,
      ),
    );
    if (input == null || !mounted) return;

    if (input.title.isEmpty) {
      AppSnackbar.error(context, 'أدخل عنوان الدرس');
      return;
    }

    if (input.videoUrl == null && input.audioUrl == null) {
      AppSnackbar.error(context, 'أضف رابط فيديو أو صوت على الأقل');
      return;
    }

    final targetOrgId = isSystemAdmin ? input.organizationId : defaultOrgId;

    try {
      await _repo.createLesson(
        title: input.title,
        videoUrl: input.videoUrl,
        audioUrl: input.audioUrl,
        durationSeconds: input.durationSeconds,
        transcript: input.transcript,
        organizationId: targetOrgId,
      );
      await _load();
      if (!mounted) return;
      AppSnackbar.success(context, 'تم نشر الدرس');
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, 'فشل النشر: $e');
    }
  }

  Future<void> _delete(DailyLesson lesson) async {
    final p = context.sohba;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الدرس؟'),
        content: Text(lesson.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('حذف', style: TextStyle(color: p.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await _repo.deleteLesson(lesson.id);
      await _load();
      if (!mounted) return;
      AppSnackbar.success(context, 'تم الحذف');
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, 'فشل: $e');
    }
  }

  String _scopeLabel(DailyLesson lesson, GroupProvider group) {
    if (lesson.isGlobal) return 'عام';
    final match = _organizations
        .where((o) => o.id == lesson.organizationId)
        .firstOrNull;
    if (match != null) return match.name;
    if (group.organization?.id == lesson.organizationId &&
        group.org.name.isNotEmpty) {
      return group.org.name;
    }
    return 'خاص بالجهة';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final auth = context.watch<AuthProvider>();
    final group = context.watch<GroupProvider>();
    final canManage = auth.isSystemAdmin || group.isOrgAdmin;
    final ownOrgId = group.managedOrgId ?? group.organization?.id;

    if (!canManage) {
      return GlassScaffold(
        appBar: AppBar(
          title: const Text('إدارة الدروس'),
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

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('إدارة الدروس'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: p.isDark ? p.mint : p.emerald,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppButton.primary(
                  label: 'درس جديد',
                  onPressed: _add,
                  icon: Icons.add,
                ),
                const SizedBox(height: 16),
                if (_lessons.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Text(
                        'لا توجد دروس — ابدأ بإضافة درس جديد',
                        style: AppText.body.copyWith(color: p.textSecondary),
                      ),
                    ),
                  )
                else
                  ..._lessons.map((l) {
                    final canDelete = auth.isSystemAdmin ||
                        (!l.isGlobal &&
                            ownOrgId != null &&
                            l.organizationId == ownOrgId);
                    final scope = _scopeLabel(l, group);

                    return SohbaCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      borderRadius: 16,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          l.title,
                          style: AppText.body.copyWith(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (l.publishDate != null)
                                Text(
                                  _fmtDate(l.publishDate!),
                                  style: AppText.label.copyWith(
                                    fontSize: 11,
                                    color: p.textSecondary,
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (l.isGlobal ? p.iman : p.emerald)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  scope,
                                  style: AppText.label.copyWith(
                                    fontSize: 10,
                                    color: l.isGlobal
                                        ? p.iman
                                        : (p.isDark ? p.mint : p.emerald),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (l.videoUrl != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_circle,
                                      size: 12,
                                      color: p.goldBright,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      l.youtubeId != null ? 'YouTube' : 'فيديو',
                                      style: AppText.label.copyWith(
                                        fontSize: 11,
                                        color: p.goldBright,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        trailing: canDelete
                            ? IconButton(
                                icon: Icon(Icons.delete_outline, color: p.error),
                                onPressed: () => _delete(l),
                              )
                            : null,
                      ),
                    );
                  }),
              ],
            ),
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _NewLessonInput {
  final String title;
  final String? videoUrl;
  final String? audioUrl;
  final int durationSeconds;
  final String? transcript;
  final String? organizationId;

  const _NewLessonInput({
    required this.title,
    this.videoUrl,
    this.audioUrl,
    required this.durationSeconds,
    this.transcript,
    this.organizationId,
  });
}

class _AddLessonDialog extends StatefulWidget {
  const _AddLessonDialog({
    required this.isSystemAdmin,
    required this.organizations,
    required this.defaultOrgId,
    required this.orgName,
  });

  final bool isSystemAdmin;
  final List<OrganizationInfo> organizations;
  final String? defaultOrgId;
  final String orgName;

  @override
  State<_AddLessonDialog> createState() => _AddLessonDialogState();
}

class _AddLessonDialogState extends State<_AddLessonDialog> {
  final _titleCtrl = TextEditingController();
  final _videoCtrl = TextEditingController();
  final _audioCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '240');
  final _transcriptCtrl = TextEditingController();
  String? _selectedOrgId;

  @override
  void initState() {
    super.initState();
    _selectedOrgId = widget.defaultOrgId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _videoCtrl.dispose();
    _audioCtrl.dispose();
    _durationCtrl.dispose();
    _transcriptCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final video = _videoCtrl.text.trim();
    final audio = _audioCtrl.text.trim();
    final transcript = _transcriptCtrl.text.trim();
    Navigator.pop(
      context,
      _NewLessonInput(
        title: _titleCtrl.text.trim(),
        videoUrl: video.isEmpty ? null : video,
        audioUrl: audio.isEmpty ? null : audio,
        durationSeconds: int.tryParse(_durationCtrl.text.trim()) ?? 240,
        transcript: transcript.isEmpty ? null : transcript,
        organizationId: _selectedOrgId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return AlertDialog(
      title: const Text('درس جديد'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isSystemAdmin) ...[
              DropdownButtonFormField<String?>(
                initialValue: _selectedOrgId,
                dropdownColor: p.sheetSurface,
                decoration: const InputDecoration(
                  labelText: 'نطاق النشر',
                  prefixIcon: Icon(Icons.apartment_rounded),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('عام (لكل الجهات)'),
                  ),
                  ...widget.organizations.map(
                    (o) => DropdownMenuItem<String?>(
                      value: o.id,
                      child: Text(o.name),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedOrgId = v),
              ),
              const SizedBox(height: 10),
            ] else if (widget.orgName.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: p.emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'سيُنشر الدرس لـ: ${widget.orgName}',
                  style: AppText.caption.copyWith(
                    color: p.isDark ? p.mint : p.emerald,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'العنوان'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _videoCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط الفيديو (YouTube / Drive / mp4)',
                prefixIcon: Icon(Icons.play_circle_outline),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _audioCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'رابط الصوت (mp3) — اختياري',
                prefixIcon: Icon(Icons.headphones),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'المدة بالثواني',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _transcriptCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'النص'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('نشر'),
        ),
      ],
    );
  }
}
