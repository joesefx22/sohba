import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'group_provider.dart';
import 'join_group_page.dart';
import 'leaderboard_provider.dart';

class GroupLeaderboardPage extends StatefulWidget {
  const GroupLeaderboardPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<GroupLeaderboardPage> createState() => _GroupLeaderboardPageState();
}

class _GroupLeaderboardPageState extends State<GroupLeaderboardPage> {
  String? _loadedGroupId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfNeeded());
  }

  void _syncIfNeeded() {
    if (!mounted) return;
    final gid = context.read<GroupProvider>().group?['id'] as String?;
    if (gid != null && gid.isNotEmpty && gid != _loadedGroupId) {
      _loadedGroupId = gid;
      context.read<LeaderboardProvider>().loadGroupMembers(groupId: gid);
    }
  }

  Future<void> _copyJoinCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    AppSnackbar.success(context, 'تم نسخ كود الانضمام: $code');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final group = context.watch<GroupProvider>();
    final auth = context.watch<AuthProvider>();
    final leaderboard = context.watch<LeaderboardProvider>();
    final currentUserId = auth.user?.id;
    final org = group.org;
    final groupId = group.group?['id'] as String?;

    if (groupId != null && groupId.isNotEmpty && groupId != _loadedGroupId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfNeeded());
    }

    final Widget content;

    if (group.group == null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SohbaCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.groups_outlined,
                  size: 48,
                  color: p.isDark ? p.goldBright : p.emerald,
                ),
                const SizedBox(height: 12),
                Text(
                  'لم تنضم إلى ${org.groupSingularBare} بعد',
                  style: AppText.subtitle.copyWith(color: p.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'أدخل كود الانضمام الذي استلمته من مشرف المدرسة أو المسجد',
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const JoinGroupPage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.key_rounded),
                  label: const Text('الانضمام بكود'),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final entries = leaderboard.memberEntries;
      final groupName = (group.group!['name'] as String?)?.trim() ?? '';
      final joinCode = group.joinCode;
      final isAdmin =
          auth.isSystemAdmin || group.isOrgAdmin || group.isGroupAdmin;

      content = RefreshIndicator(
        color: p.isDark ? p.gold : p.emerald,
        backgroundColor: p.sheetSurface,
        onRefresh: () async {
          final futures = <Future<void>>[
            leaderboard.loadGroupMembers(groupId: groupId),
          ];
          if (currentUserId != null) {
            futures.add(group.loadForUser(currentUserId));
          }
          await Future.wait(futures);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _headerPill(
              context,
              groupName: groupName.isEmpty ? org.myGroupLabel : groupName,
              orgName: org.name,
              memberCount:
                  entries.isNotEmpty ? entries.length : group.members.length,
              memberLabel: org.memberLabel,
              joinCode: isAdmin ? joinCode : null,
            ),
            const SizedBox(height: 14),
            if (leaderboard.loadingMembers && entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(
                    color: p.isDark ? p.goldBright : p.emerald,
                  ),
                ),
              )
            else if (entries.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text(
                    'لا يوجد أعضاء بعد',
                    style: AppText.body.copyWith(color: p.textSecondary),
                  ),
                ),
              )
            else
              ...entries.map(
                (entry) => _memberCard(context, entry, currentUserId),
              ),
          ],
        ),
      );
    }

    if (widget.embedded) return content;

    return GlassScaffold(
      appBar: AppBar(
        title: Text(org.myGroupLabel),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: content,
    );
  }

  Widget _headerPill(
    BuildContext context, {
    required String groupName,
    required String orgName,
    required int memberCount,
    required String memberLabel,
    required String? joinCode,
  }) {
    final p = context.sohba;
    final accent = p.isDark ? p.goldBright : p.emerald;

    return SohbaCard.featured(
      accent: p.gold,
      showRibbon: false,
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: p.gold.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  color: p.goldBright,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      groupName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.section.copyWith(
                        color: p.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      orgName.isNotEmpty
                          ? '$orgName • $memberCount $memberLabel'
                          : '$memberCount $memberLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(
                        color: p.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (joinCode != null && joinCode.isNotEmpty) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _copyJoinCode(context, joinCode),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            joinCode,
                            style: AppText.caption.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(Icons.copy_rounded, size: 14, color: accent),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _memberCard(
    BuildContext context,
    GroupMemberLeaderboardEntry entry,
    String? currentUserId,
  ) {
    final p = context.sohba;
    final isMe = currentUserId != null && entry.userId == currentUserId;
    final rankColor = p.rankColor(entry.rank);

    return SohbaCard.accent(
      accent: isMe ? p.emerald : (entry.rank <= 3 ? rankColor : p.border),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      tintColor:
          isMe ? p.emerald.withValues(alpha: p.isDark ? 0.14 : 0.08) : null,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withValues(alpha: 0.16),
              border: Border.all(color: rankColor, width: 2),
            ),
            child: Center(
              child: entry.rank <= 3
                  ? Icon(_rankIcon(entry.rank), color: rankColor, size: 22)
                  : Text(
                      '${entry.rank}',
                      style: AppText.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: rankColor,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.name,
                        style: AppText.subtitle.copyWith(
                          fontSize: 15,
                          color: isMe
                              ? (p.isDark ? p.mint : p.emerald)
                              : p.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: p.emerald,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'أنت',
                          style: AppText.label.copyWith(
                            fontSize: 9.5,
                            color: p.textOnAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _streakPill(
                      context,
                      icon: Icons.local_fire_department_rounded,
                      label: '${entry.currentStreak} يوم',
                      color: entry.currentStreak > 0
                          ? p.streak
                          : p.textSecondary,
                    ),
                    _streakPill(
                      context,
                      icon: Icons.wb_twilight_rounded,
                      label: 'فجر ${entry.fajrStreak}',
                      color: entry.fajrStreak > 0
                          ? p.prayerFajr
                          : p.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, size: 12, color: p.gold),
                  const SizedBox(width: 4),
                  Text(
                    '${entry.weeklyPoints}',
                    style: AppText.numberSmall.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.goldBright,
                    ),
                  ),
                ],
              ),
              Text(
                'هذا الأسبوع',
                style: AppText.label.copyWith(
                  fontSize: 10,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'الإجمالي ${entry.totalHasanat}',
                style: AppText.label.copyWith(
                  fontSize: 10.5,
                  color: p.isDark ? p.mint : p.emerald,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _streakPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: AppText.label.copyWith(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w700,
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
