import 'package:flutter/material.dart';

import 'package:sohba/features/lessons/daily_lesson.dart';
import 'admin_repository.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class AdminLessonsPage extends StatefulWidget {
  const AdminLessonsPage({super.key});

  @override
  State<AdminLessonsPage> createState() => _AdminLessonsPageState();
}

class _AdminLessonsPageState extends State<AdminLessonsPage> {
  late final AdminRepository _repo;
  List<DailyLesson> _lessons = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = AdminRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _lessons = await _repo.getLessons();
    } catch (e) {
      debugPrint('AdminLessons.load: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final input = await showDialog<_NewLessonInput>(
      context: context,
      builder: (_) => const _AddLessonDialog(),
    );
    if (input == null) return;

    if (input.videoUrl == null && input.audioUrl == null) {
      if (!mounted) return;
      AppSnackbar.error(context, 'أضف رابط فيديو أو صوت على الأقل');
      return;
    }

    try {
      await _repo.createLesson(
        title: input.title,
        videoUrl: input.videoUrl,
        audioUrl: input.audioUrl,
        durationSeconds: input.durationSeconds,
        transcript: input.transcript,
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
    if (ok != true) return;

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

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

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
                  ..._lessons.map(
                    (l) => SohbaCard(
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
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.publishDate != null
                                  ? _fmtDate(l.publishDate!)
                                  : '',
                              style: AppText.label.copyWith(
                                fontSize: 11,
                                color: p.textSecondary,
                              ),
                            ),
                            if (l.videoUrl != null)
                              Row(
                                children: [
                                  Icon(Icons.play_circle,
                                      size: 12, color: p.goldBright),
                                  const SizedBox(width: 4),
                                  Text(
                                    'فيديو',
                                    style: AppText.label.copyWith(
                                      fontSize: 11,
                                      color: p.goldBright,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline, color: p.error),
                          onPressed: () => _delete(l),
                        ),
                      ),
                    ),
                  ),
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

  const _NewLessonInput({
    required this.title,
    this.videoUrl,
    this.audioUrl,
    required this.durationSeconds,
    this.transcript,
  });
}

class _AddLessonDialog extends StatefulWidget {
  const _AddLessonDialog();

  @override
  State<_AddLessonDialog> createState() => _AddLessonDialogState();
}

class _AddLessonDialogState extends State<_AddLessonDialog> {
  final _titleCtrl = TextEditingController();
  final _videoCtrl = TextEditingController();
  final _audioCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '240');
  final _transcriptCtrl = TextEditingController();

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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('درس جديد'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
