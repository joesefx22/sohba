import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'daily_lesson.dart';
import 'daily_lesson_provider.dart';

class DailyLessonPage extends StatelessWidget {
  const DailyLessonPage({super.key});

  Future<void> _openVideo(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح الرابط')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<DailyLessonProvider>();
    final auth = context.watch<AuthProvider>();
    final reduced = AppMotion.reduced(context);

    final Widget body;
    if (p.loading) {
      body = Center(
        key: const ValueKey('lesson_loading'),
        child: CircularProgressIndicator(
          color: palette.isDark ? palette.goldBright : palette.emerald,
        ),
      );
    } else if (p.lesson == null) {
      body = Center(
        key: const ValueKey('lesson_empty'),
        child: Text(
          'لا يوجد درس اليوم',
          style: AppText.body.copyWith(color: palette.textSecondary),
        ),
      );
    } else {
      body = _buildLessonContent(
        context,
        lesson: p.lesson!,
        provider: p,
        userId: auth.user?.id,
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
    final hasVideo = (lesson.videoUrl ?? '').isNotEmpty;
    final listenedColor = palette.isDark ? palette.mint : palette.emerald;

    return ListView(
      key: ValueKey('lesson_${lesson.id}'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SohbaEntrance(
          key: ValueKey('lesson_card_${lesson.id}'),
          index: 0,
          child: SohbaCard.featured(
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
                        hasVideo ? Icons.play_circle_outline : Icons.headphones,
                        color: palette.iman,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      hasVideo ? 'فيديو' : lesson.durationLabel,
                      style: AppText.caption.copyWith(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                    const Spacer(),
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
                      child: provider.listened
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
                if (hasVideo) ...[
                  const SizedBox(height: 20),
                  AppButton.gold(
                    label: 'شاهد الفيديو',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => _openVideo(context, lesson.videoUrl!),
                  ),
                ],
                if ((lesson.audioUrl ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  AppButton.secondary(
                    label: 'استمع للصوت',
                    icon: Icons.headphones_rounded,
                    onPressed: () => _openVideo(context, lesson.audioUrl!),
                  ),
                ],
                if (lesson.transcript != null &&
                    lesson.transcript!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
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
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: reduced ? Duration.zero : AppMotion.normal,
                  switchInCurve: AppMotion.curve,
                  switchOutCurve: AppMotion.curve,
                  child: !provider.listened
                      ? KeyedSubtree(
                          key: const ValueKey('lesson_mark_btn'),
                          child: AppButton.primary(
                            label: 'تم الاستماع',
                            icon: Icons.check_rounded,
                            onPressed: userId == null
                                ? null
                                : () => provider.markListened(userId),
                          ),
                        )
                      : Container(
                          key: const ValueKey('lesson_done_banner'),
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
                                'أحسنت — أتممت درس اليوم',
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
      ],
    );
  }
}
