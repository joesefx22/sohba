import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'challenge_provider.dart';
import 'group_provider.dart';

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  String? _loadedGroupId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfNeeded());
  }

  void _syncIfNeeded() {
    if (!mounted) return;
    final group = context.read<GroupProvider>();
    final gid = group.group?['id'] as String?;
    if (gid != null && gid.isNotEmpty && gid != _loadedGroupId) {
      _loadedGroupId = gid;
      context.read<ChallengeProvider>().loadForGroup(
            gid,
            organizationId: group.organization?.id,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<ChallengeProvider>();
    final auth = context.watch<AuthProvider>();
    final group = context.watch<GroupProvider>();
    final org = group.org;
    final userId = auth.user?.id;
    final groupId = group.group?['id'] as String?;
    final orgId = group.organization?.id;

    if (groupId != null && groupId.isNotEmpty && groupId != _loadedGroupId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfNeeded());
    }

    final canCreateMultiGroup = auth.isSystemAdmin || group.isOrgAdmin;
    final canCreate = canCreateMultiGroup || group.isGroupAdmin;
    final canFinalize = auth.isSystemAdmin || group.isOrgAdmin;

    final body = p.loading
        ? Center(
            child: CircularProgressIndicator(
              color: palette.isDark ? palette.mint : palette.emerald,
            ),
          )
        : RefreshIndicator(
            color: palette.isDark ? palette.gold : palette.emerald,
            backgroundColor: palette.sheetSurface,
            onRefresh: () async {
              if (groupId != null) {
                await p.loadForGroup(groupId, organizationId: orgId);
              }
            },
            child: p.challenges.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      if (widget.embedded && canCreate && userId != null) ...[
                        AppButton.primary(
                          label: 'إنشاء تحدي جديد',
                          icon: Icons.add_rounded,
                          expanded: true,
                          onPressed: () => _showCreate(
                            context,
                            userId: userId,
                            canCreateMultiGroup: canCreateMultiGroup,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text(
                            'لا توجد تحديات حالياً في ${org.name.isNotEmpty ? org.name : org.myGroupLabel}',
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      if (widget.embedded && canCreate && userId != null) ...[
                        AppButton.primary(
                          label: 'إنشاء تحدي جديد',
                          icon: Icons.add_rounded,
                          expanded: true,
                          onPressed: () => _showCreate(
                            context,
                            userId: userId,
                            canCreateMultiGroup: canCreateMultiGroup,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      ...p.challenges.map((c) {
                        final participants = p.participantsOf(c.id);
                        final mine = userId == null
                            ? null
                            : participants
                                .where((pp) => pp.userId == userId)
                                .firstOrNull;
                        return SohbaCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.title,
                                      style: AppText.section.copyWith(
                                        fontSize: 18,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (canFinalize && !c.isFinished)
                                    IconButton(
                                      icon: Icon(
                                        Icons.flag_circle_outlined,
                                        color: palette.warning,
                                      ),
                                      tooltip: 'إنهاء وإعلان الفائز',
                                      onPressed: () =>
                                          _finalize(context, c.id),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${c.targetDays} يوم • ${participants.length} مشارك',
                                style: AppText.caption.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                              if (c.isFinished &&
                                  (c.winnerName ?? '').isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.gold.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color:
                                          palette.gold.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.emoji_events_rounded,
                                        size: 16,
                                        color: palette.goldBright,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'الفائز: ${c.winnerName}',
                                          style: AppText.caption.copyWith(
                                            color: palette.goldBright,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              if (mine != null) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: LinearProgressIndicator(
                                    value: (mine.progress / c.targetDays)
                                        .clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: palette.progressTrack,
                                    valueColor: AlwaysStoppedAnimation(
                                      palette.isDark
                                          ? palette.mint
                                          : palette.emerald,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  mine.completed
                                      ? 'أكملت التحدي ✓'
                                      : '${mine.progress}/${c.targetDays}',
                                  style: AppText.caption.copyWith(
                                    color: mine.completed
                                        ? palette.emerald
                                        : palette.textSecondary,
                                    fontWeight: mine.completed
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ] else if (userId != null && !c.isFinished)
                                OutlinedButton(
                                  onPressed: () => p.join(
                                    challengeId: c.id,
                                    userId: userId,
                                    groupId: groupId ?? c.groupId,
                                    organizationId: orgId,
                                  ),
                                  child: const Text('انضمام'),
                                ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
          );

    if (widget.embedded) return body;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('التحديات'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (canCreate && userId != null)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showCreate(
                context,
                userId: userId,
                canCreateMultiGroup: canCreateMultiGroup,
              ),
            ),
        ],
      ),
      body: body,
    );
  }

  Future<void> _finalize(BuildContext context, String challengeId) async {
    final p = context.sohba;
    final group = context.read<GroupProvider>();
    final org = group.org;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إنهاء التحدي؟'),
        content: Text(
          'سيتم تحديد ${org.groupSingular} الفائز وإرسال إشعار لكل الأعضاء.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('إنهاء', style: TextStyle(color: p.warning)),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final gid = group.group?['id'] as String?;
    if (gid == null) return;

    try {
      final winner = await context.read<ChallengeProvider>().finalize(
            challengeId: challengeId,
            groupId: gid,
            organizationId: group.organization?.id,
          );
      if (!context.mounted) return;
      AppSnackbar.success(context, 'الفائز: $winner');
    } catch (e) {
      if (!context.mounted) return;
      AppSnackbar.error(context, 'فشل: $e');
    }
  }

  Future<void> _showCreate(
    BuildContext context, {
    required String userId,
    required bool canCreateMultiGroup,
  }) async {
    final groupProvider = context.read<GroupProvider>();
    final group = groupProvider.group;
    final groupId = group?['id'] as String?;
    final orgId = groupProvider.organization?.id ?? groupProvider.managedOrgId;
    if (groupId == null) return;

    final challengeProvider = context.read<ChallengeProvider>();
    final orgGroups = canCreateMultiGroup
        ? await challengeProvider.loadAvailableGroups(organizationId: orgId)
        : const <Map<String, dynamic>>[];

    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateChallengeSheet(
        userId: userId,
        currentGroupId: groupId,
        organizationId: orgId,
        org: groupProvider.org,
        canCreateMultiGroup: canCreateMultiGroup,
        orgGroups: orgGroups,
      ),
    );
  }
}

class _CreateChallengeSheet extends StatefulWidget {
  final String userId;
  final String currentGroupId;
  final String? organizationId;
  final OrganizationInfo org;
  final bool canCreateMultiGroup;
  final List<Map<String, dynamic>> orgGroups;

  const _CreateChallengeSheet({
    required this.userId,
    required this.currentGroupId,
    required this.organizationId,
    required this.org,
    required this.canCreateMultiGroup,
    required this.orgGroups,
  });

  @override
  State<_CreateChallengeSheet> createState() => _CreateChallengeSheetState();
}

class _CreateChallengeSheetState extends State<_CreateChallengeSheet> {
  final _titleCtrl = TextEditingController();
  late final Set<String> _selectedIds;
  int _days = 7;
  String _type = 'fajr_streak';
  TimeOfDay _time = const TimeOfDay(hour: 5, minute: 0);
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedIds = {widget.currentGroupId};
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    if (widget.canCreateMultiGroup && _selectedIds.isEmpty) return;

    setState(() => _submitting = true);
    try {
      final provider = context.read<ChallengeProvider>();
      if (widget.canCreateMultiGroup) {
        final dailyTime =
            '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
        await provider.createMultiGroup(
          groupId: widget.currentGroupId,
          organizationId: widget.organizationId,
          title: title,
          type: _type,
          dailyTime: dailyTime,
          targetDays: _days,
          groupIds: _selectedIds.toList(),
        );
      } else {
        await provider.create(
          groupId: widget.currentGroupId,
          organizationId: widget.organizationId,
          userId: widget.userId,
          title: title,
          type: _type,
          targetDays: _days,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        AppSnackbar.error(context, 'فشل: $e');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تحدي جديد',
              style: AppText.section.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'عنوان التحدي',
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _type,
              dropdownColor: p.sheetSurface,
              decoration: const InputDecoration(
                labelText: 'النوع',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'fajr_streak',
                  child: Text('الفجر جماعة'),
                ),
                DropdownMenuItem(
                  value: 'all_prayers',
                  child: Text('كل الصلوات'),
                ),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'fajr_streak'),
            ),
            const SizedBox(height: 16),
            if (widget.canCreateMultiGroup)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'الوقت اليومي',
                  style: AppText.body.copyWith(color: p.textPrimary),
                ),
                trailing: Text(
                  _time.format(context),
                  style: AppText.body.copyWith(
                    color: p.goldBright,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _time,
                  );
                  if (picked != null && mounted) {
                    setState(() => _time = picked);
                  }
                },
              ),
            Row(
              children: [
                Text(
                  'عدد الأيام: ',
                  style: AppText.body.copyWith(color: p.textPrimary),
                ),
                Expanded(
                  child: Slider(
                    value: _days.toDouble(),
                    min: 3,
                    max: 30,
                    divisions: 27,
                    label: '$_days',
                    onChanged: (v) => setState(() => _days = v.round()),
                  ),
                ),
                Text(
                  '$_days',
                  style: AppText.body.copyWith(
                    color: p.goldBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (widget.canCreateMultiGroup && widget.orgGroups.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${widget.org.groupPlural} المشاركة:',
                style: AppText.body.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ...widget.orgGroups.map(
                (g) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    g['name'] as String? ?? '',
                    style: AppText.body.copyWith(color: p.textPrimary),
                  ),
                  value: _selectedIds.contains(g['id']),
                  onChanged: (v) => setState(() {
                    final id = g['id'] as String?;
                    if (id == null) return;
                    if (v == true) {
                      _selectedIds.add(id);
                    } else {
                      _selectedIds.remove(id);
                    }
                  }),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_submitting ? 'جارٍ الإنشاء...' : 'إنشاء'),
            ),
          ],
        ),
      ),
    );
  }
}
