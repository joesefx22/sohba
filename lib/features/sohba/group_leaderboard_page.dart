import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'group_provider.dart';
import 'join_group_page.dart';

class GroupLeaderboardPage extends StatelessWidget {
  const GroupLeaderboardPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final group = context.watch<GroupProvider>();
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.user?.id;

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
                  'لم تنضم إلى مجموعة بعد',
                  style: AppText.subtitle.copyWith(color: p.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'انضم إلى صحبة صالحة أو أنشئ مجموعتك الخاصة',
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
                  icon: const Icon(Icons.group_add_rounded),
                  label: const Text('الانضمام أو إنشاء مجموعة'),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final sorted = List<Map<String, dynamic>>.from(group.members);
      sorted.sort((a, b) {
        final ap = a['profiles'] as Map<String, dynamic>?;
        final bp = b['profiles'] as Map<String, dynamic>?;
        final aStreak = ((ap?['current_streak'] ?? 0) as num).toInt();
        final bStreak = ((bp?['current_streak'] ?? 0) as num).toInt();
        if (aStreak != bStreak) return bStreak.compareTo(aStreak);
        final aH = ((ap?['total_hasanat'] ?? 0) as num).toInt();
        final bH = ((bp?['total_hasanat'] ?? 0) as num).toInt();
        return bH.compareTo(aH);
      });

      final groupName = (group.group!['name'] as String?)?.trim() ?? '';

      content = RefreshIndicator(
        color: p.isDark ? p.gold : p.emerald,
        backgroundColor: p.sheetSurface,
        onRefresh: () async {
          if (currentUserId != null) {
            await group.loadForUser(currentUserId);
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            SohbaCard.featured(
              accent: p.gold,
              showRibbon: false,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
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
                          groupName.isEmpty ? 'مجموعتي' : groupName,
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
                          '${sorted.length} عضو في الصحبة',
                          style: AppText.caption.copyWith(
                            color: p.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (sorted.isEmpty)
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
              ...List.generate(
                sorted.length,
                (i) => _memberCard(context, i + 1, sorted[i], currentUserId),
              ),
          ],
        ),
      );
    }

    if (embedded) return content;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('مجموعتي'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: content,
    );
  }

  Widget _memberCard(
    BuildContext context,
    int rank,
    Map<String, dynamic> member,
    String? currentUserId,
  ) {
    final p = context.sohba;
    final profile = member['profiles'] as Map<String, dynamic>?;
    final name = (profile?['name'] as String?) ?? 'عضو';
    final streak = ((profile?['current_streak'] ?? 0) as num).toInt();
    final hasanat = ((profile?['total_hasanat'] ?? 0) as num).toInt();
    final userId = member['user_id'] as String?;
    final isMe = currentUserId != null && userId == currentUserId;
    final rankColor = p.rankColor(rank);

    return SohbaCard.accent(
      accent: isMe ? p.emerald : (rank <= 3 ? rankColor : p.border),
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
              child: rank <= 3
                  ? Icon(_rankIcon(rank), color: rankColor, size: 22)
                  : Text(
                      '$rank',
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
                        name,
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
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (streak > 0) ...[
                      Icon(
                        Icons.local_fire_department,
                        size: 14,
                        color: p.streak,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak يوم',
                        style: AppText.caption.copyWith(
                          fontSize: 12,
                          color: p.streak,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ] else
                      Text(
                        'لا توجد سلسلة',
                        style: AppText.caption.copyWith(
                          fontSize: 11,
                          color: p.textSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, size: 12, color: p.gold),
                  const SizedBox(width: 4),
                  Text(
                    '$hasanat',
                    style: AppText.numberSmall.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: p.goldBright,
                    ),
                  ),
                ],
              ),
              Text(
                'حسنة',
                style: AppText.caption.copyWith(color: p.textSecondary),
              ),
            ],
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
