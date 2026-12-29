import 'package:flutter/material.dart' hide Title;
import 'package:provider/provider.dart';

import 'title.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'title_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class TitlesPage extends StatefulWidget {
  final bool embedded;
  const TitlesPage({super.key, this.embedded = false});

  @override
  State<TitlesPage> createState() => _TitlesPageState();
}

class _TitlesPageState extends State<TitlesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<AuthProvider>().user?.id;
      if (uid != null) context.read<TitleProvider>().loadForUser(uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<TitleProvider>();

    final content = p.loading
        ? Center(
            child: CircularProgressIndicator(
              color: palette.isDark ? palette.goldBright : palette.emerald,
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (p.activeTitle != null) ...[
                _section(context, 'لقبك الحالي'),
                _activeTitleCard(context, p.activeTitle!),
                const SizedBox(height: 20),
              ],
              if (p.unlockedTitles.isNotEmpty) ...[
                _section(context, 'الألقاب المكتسبة'),
                ...p.unlockedTitles.map((t) => _titleCard(context, t, true)),
                const SizedBox(height: 20),
              ],
              if (p.lockedTitles.isNotEmpty) ...[
                _section(context, 'الألقاب المقفلة'),
                ...p.lockedTitles.map((t) => _titleCard(context, t, false)),
              ],
            ],
          );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: content,
      );
    }

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('الألقاب'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: content,
    );
  }

  Widget _section(BuildContext context, String title) {
    final p = context.sohba;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 4, top: 6),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: p.isDark ? p.gold : p.emerald,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: AppText.section.copyWith(
              color: p.isDark ? p.goldBright : p.emerald,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeTitleCard(BuildContext context, Title title) {
    final p = context.sohba;
    return SohbaCard.featured(
      accent: p.gold,
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.gold.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: p.gold.withValues(alpha: 0.48),
                width: 2,
              ),
            ),
            child: Icon(title.iconData, color: p.goldBright, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.nameAr,
                  style: AppText.section.copyWith(
                    color: p.goldBright,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title.description,
                  style: AppText.caption.copyWith(color: p.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleCard(BuildContext context, Title title, bool unlocked) {
    final p = context.sohba;
    final accent = unlocked ? p.gold : p.border;
    return SohbaCard.accent(
      accent: accent,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      onTap: unlocked ? () => _setActive(title) : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: unlocked
                  ? p.gold.withValues(alpha: 0.16)
                  : p.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(
                color: unlocked ? p.gold.withValues(alpha: 0.42) : p.border,
              ),
            ),
            child: Icon(
              unlocked ? title.iconData : Icons.help_outline,
              color: unlocked ? p.goldBright : p.textSecondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unlocked ? title.nameAr : 'لقب مقفل',
                  style: AppText.body.copyWith(
                    color: unlocked ? p.textPrimary : p.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  title.description,
                  style: AppText.caption.copyWith(color: p.textSecondary),
                ),
              ],
            ),
          ),
          if (unlocked)
            IconButton(
              icon: Icon(
                Icons.check_circle_outline,
                color: p.isDark ? p.mint : p.emerald,
                size: 22,
              ),
              onPressed: () => _setActive(title),
            ),
        ],
      ),
    );
  }

  Future<void> _setActive(Title title) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    final p = context.read<TitleProvider>();
    final ok = await p.setActive(userId, title.id);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.success(context, 'تم تفعيل اللقب: ${title.nameAr}');
    } else {
      AppSnackbar.error(context, 'فشل');
    }
  }
}
