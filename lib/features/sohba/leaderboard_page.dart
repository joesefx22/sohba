import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'leaderboard_provider.dart';

class LeaderboardPage extends StatefulWidget {
  final bool embedded;

  const LeaderboardPage({super.key, this.embedded = false});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  bool _showMe = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LeaderboardProvider>().load();
      _loadShowMe();
    });
  }

  Future<void> _loadShowMe() async {
    final auth = context.read<AuthProvider>();
    final v = auth.profile?['show_in_leaderboard'] as bool?;
    if (mounted) setState(() => _showMe = v ?? true);
  }

  Future<void> _toggleShowMe(bool v) async {
    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id;
    if (userId == null) return;

    final leaderboard = context.read<LeaderboardProvider>();
    setState(() => _showMe = v);
    try {
      await leaderboard.setShowInLeaderboard(userId: userId, show: v);
      await auth.refreshProfile();
    } catch (e) {
      if (!mounted) return;
      setState(() => _showMe = !v);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<LeaderboardProvider>();
    final auth = context.watch<AuthProvider>();
    final myId = auth.user?.id;

    final body = p.loading
        ? Center(
            child: CircularProgressIndicator(
              color: palette.isDark ? palette.goldBright : palette.emerald,
            ),
          )
        : RefreshIndicator(
            color: palette.isDark ? palette.gold : palette.emerald,
            backgroundColor: palette.sheetSurface,
            onRefresh: () => p.load(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                SohbaCard.accent(
                  accent: _showMe ? palette.emerald : palette.border,
                  borderRadius: 20,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: SwitchListTile(
                    title: Text(
                      'إظهار اسمي في الترتيب',
                      style: AppText.body.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'سيبقى اسمك مخفياً "عبد من عباد الله" إن عطّلت',
                      style: AppText.caption.copyWith(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                    value: _showMe,
                    onChanged: _toggleShowMe,
                  ),
                ),
                const SizedBox(height: 16),
                if (p.entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'لا توجد بيانات هذا الأسبوع',
                        style: AppText.body.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  ...p.entries.map((e) {
                    final isMe = e.userId == myId;
                    return _entryCard(context, e, isMe);
                  }),
              ],
            ),
          );

    if (widget.embedded) return body;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('الترتيب الأسبوعي'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: body,
    );
  }

  Widget _entryCard(BuildContext context, LeaderboardEntry e, bool isMe) {
    final p = context.sohba;
    final rankColor = e.rank <= 3 ? p.rankColor(e.rank) : p.gold;
    final accent = isMe ? p.emerald : rankColor;

    return SohbaCard.accent(
      accent: accent,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      tintColor:
          isMe ? p.emerald.withValues(alpha: p.isDark ? 0.14 : 0.08) : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withValues(alpha: 0.16),
              border: Border.all(
                color: rankColor.withValues(alpha: 0.65),
                width: 2,
              ),
            ),
            child: Center(
              child: e.rank <= 3
                  ? Icon(_rankIcon(e.rank), color: rankColor, size: 20)
                  : Text(
                      '${e.rank}',
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: rankColor,
                        fontSize: 13,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    isMe ? 'أنت' : e.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      color: isMe
                          ? (p.isDark ? p.mint : p.emerald)
                          : p.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (e.currentStreak > 0) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.local_fire_department, size: 13, color: p.streak),
                  Text(
                    '${e.currentStreak}',
                    style: AppText.label.copyWith(
                      fontSize: 11,
                      color: p.streak,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '${e.weeklyPoints}',
            style: AppText.numberSmall.copyWith(
              fontSize: 16,
              color: p.goldBright,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'حسنة',
            style: AppText.label.copyWith(
              fontSize: 10,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  IconData _rankIcon(int rank) {
    switch (rank) {
      case 1:
        return Icons.workspace_premium;
      case 2:
        return Icons.military_tech;
      case 3:
        return Icons.emoji_events;
      default:
        return Icons.person;
    }
  }
}
