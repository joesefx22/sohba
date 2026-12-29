import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'daily_lesson.dart';
import 'daily_lesson_provider.dart';

class DailyLessonPage extends StatefulWidget {
  const DailyLessonPage({super.key});

  @override
  State<DailyLessonPage> createState() => _DailyLessonPageState();
}

class _DailyLessonPageState extends State<DailyLessonPage> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<DailyLessonProvider>();
      final userId = context.read<AuthProvider>().user?.id;
      if (provider.lessons.isEmpty && !provider.loading && userId != null) {
        provider.loadForUser(userId);
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openExternalLink(BuildContext context, String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      AppSnackbar.error(context, 'الرابط غير صالح');
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      AppSnackbar.error(context, 'تعذّر فتح الرابط');
    }
  }

  void _selectArchiveLesson(DailyLessonProvider provider, DailyLesson target) {
    provider.selectLesson(target);
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.normal,
        curve: AppMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<DailyLessonProvider>();
    final auth = context.watch<AuthProvider>();
    final reduced = AppMotion.reduced(context);
    final activeLesson = p.activeLesson;

    final Widget body;
    if (p.loading && activeLesson == null) {
      body = Center(
        key: const ValueKey('lesson_loading'),
        child: CircularProgressIndicator(
          color: palette.isDark ? palette.goldBright : palette.emerald,
        ),
      );
    } else if (activeLesson == null) {
      body = Center(
        key: const ValueKey('lesson_empty'),
        child: Text(
          'لا يوجد درس اليوم',
          style: AppText.body.copyWith(color: palette.textSecondary),
        ),
      );
    } else {
      body = RefreshIndicator(
        key: const ValueKey('lesson_list'),
        color: palette.isDark ? palette.gold : palette.emerald,
        backgroundColor: palette.sheetSurface,
        onRefresh: () async {
          final uid = auth.user?.id;
          if (uid != null) {
            await p.loadForUser(uid);
          }
        },
        child: _buildLessonContent(
          context,
          lesson: activeLesson,
          provider: p,
          userId: auth.user?.id,
        ),
      );
    }

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('درس اليوم'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: AnimatedSwitcher(
        duration: reduced ? Duration.zero : AppMotion.normal,
        switchInCurve: AppMotion.curve,
        switchOutCurve: AppMotion.curve,
        child: body,
      ),
    );
  }

  Widget _buildLessonContent(
    BuildContext context, {
    required DailyLesson lesson,
    required DailyLessonProvider provider,
    required String? userId,
  }) {
    final palette = context.sohba;
    final reduced = AppMotion.reduced(context);
    final hasVideo = (lesson.videoUrl ?? '').trim().isNotEmpty;
    final hasAudio = (lesson.audioUrl ?? '').trim().isNotEmpty;
    final ytThumb = lesson.youtubeThumbnail;
    final listenedColor = palette.isDark ? palette.mint : palette.emerald;
    final isListened = provider.isListened(lesson.id);
    final isLatest = provider.latestLesson?.id == lesson.id;
    final previousLessons = provider.lessons
        .where((l) => l.id != lesson.id)
        .toList();

    return ListView(
      controller: _scrollCtrl,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        AnimatedSwitcher(
          duration: reduced ? Duration.zero : AppMotion.normal,
          switchInCurve: AppMotion.curve,
          switchOutCurve: AppMotion.curve,
          child: SohbaCard.featured(
            key: ValueKey('lesson_card_${lesson.id}'),
            accent: palette.iman,
            borderRadius: 24,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.iman.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        hasVideo
                            ? Icons.play_circle_outline_rounded
                            : Icons.headphones_rounded,
                        color: palette.iman,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasVideo ? 'فيديو' : lesson.durationLabel,
                            style: AppText.caption.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                          if (lesson.publishDate != null)
                            Text(
                              _fmtDate(lesson.publishDate!),
                              style: AppText.label.copyWith(
                                fontSize: 11,
                                color: palette.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!isLatest && provider.latestLesson != null) ...[
                      TextButton(
                        onPressed: () => _selectArchiveLesson(
                          provider,
                          provider.latestLesson!,
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'درس اليوم',
                          style: AppText.label.copyWith(
                            color: palette.goldBright,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    AnimatedSwitcher(
                      duration: reduced ? Duration.zero : AppMotion.normal,
                      switchInCurve: AppMotion.emphasizedCurve,
                      switchOutCurve: AppMotion.curve,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.85, end: 1.0)
                              .animate(anim),
                          child: child,
                        ),
                      ),
                      child: isListened
                          ? Container(
                              key: const ValueKey('lesson_listened_pill'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: listenedColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: listenedColor,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'تم',
                                    style: AppText.caption.copyWith(
                                      color: listenedColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('lesson_not_listened_pill'),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  lesson.title,
                  style: AppText.heading.copyWith(
                    color: palette.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                if (ytThumb != null && hasVideo) ...[
                  const SizedBox(height: 16),
                  _YouTubeThumbnailPreview(
                    thumbnailUrl: ytThumb,
                    durationLabel: (lesson.durationSeconds ?? 0) > 0
                        ? lesson.durationLabel
                        : null,
                    onTap: () => _openExternalLink(context, lesson.videoUrl!),
                  ),
                ],
                if (hasVideo) ...[
                  const SizedBox(height: 16),
                  AppButton.gold(
                    label: 'شاهد الفيديو',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () =>
                        _openExternalLink(context, lesson.videoUrl!),
                  ),
                ],
                if (hasAudio) ...[
                  const SizedBox(height: 10),
                  AppButton.secondary(
                    label: 'استمع للصوت',
                    icon: Icons.headphones_rounded,
                    onPressed: () =>
                        _openExternalLink(context, lesson.audioUrl!),
                  ),
                ],
                if (lesson.transcript != null &&
                    lesson.transcript!.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      lesson.transcript!,
                      style: AppText.body.copyWith(
                        fontSize: 14,
                        height: 1.8,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: reduced ? Duration.zero : AppMotion.normal,
                  switchInCurve: AppMotion.curve,
                  switchOutCurve: AppMotion.curve,
                  child: !isListened
                      ? KeyedSubtree(
                          key: ValueKey('lesson_mark_btn_${lesson.id}'),
                          child: AppButton.primary(
                            label: 'تم الاستماع',
                            icon: Icons.check_rounded,
                            onPressed: userId == null
                                ? null
                                : () => provider.markListened(
                                      userId,
                                      lessonId: lesson.id,
                                    ),
                          ),
                        )
                      : Container(
                          key: ValueKey('lesson_done_banner_${lesson.id}'),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: listenedColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: listenedColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: listenedColor,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isLatest
                                    ? 'أحسنت — أتممت درس اليوم'
                                    : 'أحسنت — أتممت هذا الدرس',
                                style: AppText.body.copyWith(
                                  color: listenedColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        if (previousLessons.isNotEmpty) ...[
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    gradient: palette.isDark
                        ? palette.goldGradient
                        : palette.primaryGradient,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'الدروس السابقة',
                  style: AppText.subtitle.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    '${previousLessons.length}',
                    style: AppText.label.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ...previousLessons.map(
            (item) => _ArchiveLessonTile(
              lesson: item,
              listened: provider.isListened(item.id),
              dateLabel: item.publishDate != null
                  ? _fmtDate(item.publishDate!)
                  : null,
              onTap: () => _selectArchiveLesson(provider, item),
            ),
          ),
        ],
      ],
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _YouTubeThumbnailPreview extends StatelessWidget {
  const _YouTubeThumbnailPreview({
    required this.thumbnailUrl,
    required this.onTap,
    this.durationLabel,
  });

  final String thumbnailUrl;
  final VoidCallback onTap;
  final String? durationLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final dark = SohbaPalette.dark;

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                thumbnailUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _fallbackBackground(p, loading: true);
                },
                errorBuilder: (_, _, _) => _fallbackBackground(p),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      dark.background.withValues(alpha: 0.22),
                      dark.background.withValues(alpha: 0.48),
                    ],
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: p.goldGradient,
                    boxShadow: [
                      BoxShadow(
                        color: p.gold.withValues(alpha: 0.50),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 36,
                    color: p.textOnAccent,
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: dark.background.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: dark.gold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 12,
                        color: dark.goldBright,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        durationLabel != null
                            ? 'YouTube • $durationLabel'
                            : 'YouTube',
                        style: AppText.label.copyWith(
                          color: dark.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackBackground(SohbaPalette p, {bool loading = false}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.surfaceElevated, p.surfaceMuted],
        ),
      ),
      child: Center(
        child: loading
            ? SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: p.goldBright,
                ),
              )
            : Icon(
                Icons.ondemand_video_rounded,
                size: 46,
                color: p.textSecondary.withValues(alpha: 0.45),
              ),
      ),
    );
  }
}

class _ArchiveLessonTile extends StatelessWidget {
  const _ArchiveLessonTile({
    required this.lesson,
    required this.listened,
    required this.onTap,
    this.dateLabel,
  });

  final DailyLesson lesson;
  final bool listened;
  final String? dateLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final ytThumb = lesson.youtubeThumbnail;
    final hasVideo = (lesson.videoUrl ?? '').trim().isNotEmpty;
    final doneColor = p.isDark ? p.mint : p.emerald;

    return SohbaCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      borderRadius: 16,
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 84,
              height: 52,
              child: ytThumb != null
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          ytThumb,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _miniPlaceholder(p, true),
                        ),
                        Center(
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p.gold.withValues(alpha: 0.9),
                            ),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 16,
                              color: p.textOnAccent,
                            ),
                          ),
                        ),
                      ],
                    )
                  : _miniPlaceholder(p, hasVideo),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (dateLabel != null) ...[
                      Text(
                        dateLabel!,
                        style: AppText.label.copyWith(
                          fontSize: 11,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (listened)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: doneColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'تم الاستماع',
                            style: AppText.label.copyWith(
                              fontSize: 10.5,
                              color: doneColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left_rounded, color: p.textSecondary),
        ],
      ),
    );
  }

  Widget _miniPlaceholder(SohbaPalette p, bool hasVideo) {
    return Container(
      color: p.surfaceElevated,
      child: Center(
        child: Icon(
          hasVideo ? Icons.play_circle_outline_rounded : Icons.headphones_rounded,
          color: p.iman,
          size: 24,
        ),
      ),
    );
  }
}
