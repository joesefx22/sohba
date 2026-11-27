import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/auth_provider.dart';
import '../../providers/challenge_provider.dart';
import '../../providers/group_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/glass_scaffold.dart';

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key});

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final gid = context.read<GroupProvider>().group?['id'] as String?;
      if (gid != null) context.read<ChallengeProvider>().loadForGroup(gid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ChallengeProvider>();
    final auth = context.watch<AuthProvider>();
    final group = context.watch<GroupProvider>();

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('التحديات'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (group.isAdmin)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => _showCreate(context, auth.user!.id),
            ),
        ],
      ),
      body: SafeArea(
        child: p.loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.mint))
            : p.challenges.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد تحديات — ابدأ واحدًا مع إخوانك',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: p.challenges.map((c) {
                      final participants = p.participantsOf(c.id);
                      final mine = participants
                          .where((pp) => pp.userId == auth.user!.id)
                          .firstOrNull;
                      return GlassContainer(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(c.title,
                                      style: AppText.section
                                          .copyWith(fontSize: 18)),
                                ),
                                if (group.isAdmin)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.flag_circle_outlined,
                                      color: AppColors.warning,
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
                              style: AppText.caption,
                            ),
                            const SizedBox(height: 12),
                            if (mine != null) ...[
                              LinearProgressIndicator(
                                value: (mine.progress / c.targetDays)
                                    .clamp(0.0, 1.0),
                                backgroundColor: Colors.white24,
                                valueColor: const AlwaysStoppedAnimation(
                                    AppColors.mint),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                mine.completed
                                    ? 'أكملت التحدي ✓'
                                    : '${mine.progress}/${c.targetDays}',
                                style: AppText.caption.copyWith(
                                  color: mine.completed
                                      ? AppColors.emerald
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ] else
                              OutlinedButton(
                                onPressed: () => p.join(
                                  challengeId: c.id,
                                  userId: auth.user!.id,
                                  groupId: c.groupId,
                                ),
                                child: const Text('انضمام'),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
      ),
    );
  }

  Future<void> _finalize(BuildContext context, String challengeId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: const Text('إنهاء التحدي؟',
            style: TextStyle(color: AppColors.text)),
        content: const Text(
          'سيتم تحديد الفريق الفائز وإرسال إشعار لكل الأعضاء.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إنهاء',
                style: TextStyle(color: AppColors.warning)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final res = await Supabase.instance.client.rpc(
        'finalize_challenge_and_notify',
        params: {'p_challenge_id': challengeId},
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('الفائز: $res'),
          backgroundColor: AppColors.emerald,
        ),
      );
      final gid = context.read<GroupProvider>().group?['id'] as String?;
      if (gid != null) {
        await context.read<ChallengeProvider>().loadForGroup(gid);
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل: $e')),
      );
    }
  }

  Future<void> _showCreate(BuildContext context, String userId) async {
    final group = context.read<GroupProvider>().group;
    if (group == null) return;

    final titleCtrl = TextEditingController();
    int days = 7;
    String type = 'fajr_streak';
    TimeOfDay time = const TimeOfDay(hour: 5, minute: 0);

    // جلب كل المجموعات (للأدمن)
    List<Map<String, dynamic>> allGroups = [];
    try {
      final res = await Supabase.instance.client
          .from('groups')
          .select('id, name')
          .order('name');
      allGroups = (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('load groups: $e');
    }
    final selectedIds = <String>{group['id'] as String};

    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: 24 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('تحدي جديد',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.text)),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  style: const TextStyle(color: AppColors.text),
                  decoration: const InputDecoration(
                    labelText: 'عنوان التحدي',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(
                      labelText: 'النوع', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(
                        value: 'fajr_streak', child: Text('الفجر جماعة')),
                    DropdownMenuItem(
                        value: 'all_prayers', child: Text('كل الصلوات')),
                  ],
                  onChanged: (v) =>
                      setSheet(() => type = v ?? 'fajr_streak'),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('الوقت اليومي',
                      style: TextStyle(color: AppColors.text)),
                  trailing: Text(
                    time.format(ctx),
                    style: const TextStyle(
                        color: AppColors.goldBright,
                        fontWeight: FontWeight.bold),
                  ),
                  onTap: () async {
                    final picked =
                        await showTimePicker(context: ctx, initialTime: time);
                    if (picked != null) setSheet(() => time = picked);
                  },
                ),
                Row(
                  children: [
                    const Text('عدد الأيام: ',
                        style: TextStyle(color: AppColors.text)),
                    Expanded(
                      child: Slider(
                        value: days.toDouble(),
                        min: 3,
                        max: 30,
                        divisions: 27,
                        label: '$days',
                        onChanged: (v) => setSheet(() => days = v.round()),
                      ),
                    ),
                    Text('$days',
                        style: const TextStyle(color: AppColors.goldBright)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('الفرق المشاركة:',
                    style: TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ...allGroups.map((g) => CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(g['name'] as String? ?? '',
                          style: const TextStyle(color: AppColors.text)),
                      value: selectedIds.contains(g['id']),
                      activeColor: AppColors.goldBright,
                      onChanged: (v) => setSheet(() {
                        if (v == true) {
                          selectedIds.add(g['id'] as String);
                        } else {
                          selectedIds.remove(g['id'] as String);
                        }
                      }),
                    )),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty ||
                        selectedIds.isEmpty) {
                      return;
                    }
                    try {
                      await Supabase.instance.client.rpc(
                        'create_multi_group_challenge',
                        params: {
                          'p_title': titleCtrl.text.trim(),
                          'p_type': type,
                          'p_daily_time':
                              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                          'p_target_days': days,
                          'p_group_ids': selectedIds.toList(),
                        },
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        final gid = group['id'] as String;
                        await context
                            .read<ChallengeProvider>()
                            .loadForGroup(gid);
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('فشل: $e')),
                        );
                      }
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('إنشاء'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}