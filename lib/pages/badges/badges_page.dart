import 'package:flutter/material.dart' hide Badge;
import 'package:provider/provider.dart';

import '../../models/badge.dart';
import '../../providers/badge_provider.dart';
import '../../theme/app_text.dart';

class BadgesPage extends StatelessWidget {
  const BadgesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BadgeProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F3),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _headerCard(provider),
            const SizedBox(height: 16),
            ...BadgeCategory.values.map((cat) {
              final list = provider.byCategory(cat);
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(cat.labelAr),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.62,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final b = list[i];
                      final unlocked = provider.isUnlocked(b.id);
                      return _MedalCard(
                        badge: b,
                        unlocked: unlocked,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _headerCard(BadgeProvider provider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF146C43), Color(0xFF1E9B6B)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.emoji_events_rounded,
                    color: Color(0xFFFFE082), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الميداليات',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${provider.unlockedCount} / ${provider.totalCount} مفتوحة',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: provider.completionPercent,
              minHeight: 10,
              backgroundColor: Colors.white24,
              valueColor:
                  const AlwaysStoppedAnimation(Color(0xFFFFE082)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String label) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFF146C43),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF146C43),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════
class _MedalCard extends StatelessWidget {
  const _MedalCard({required this.badge, required this.unlocked});

  final Badge badge;
  final bool unlocked;

  Color get _primaryColor {
    switch (badge.tier) {
      case BadgeTier.bronze: return const Color(0xFFB87333);
      case BadgeTier.silver: return const Color(0xFF9EAEA7);
      case BadgeTier.gold: return const Color(0xFFD4A017);
      case BadgeTier.platinum: return const Color(0xFF6DE7B0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = 0; // placeholder — BadgeProvider could expose progress
    final target = badge.targetValue ?? 1;
    final ratio = target == 0 ? 0.0 : (current / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? const Color(0xFFFFFDF4) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: unlocked ? const Color(0xFFE6C86E) : const Color(0xFFEAECE8),
          width: unlocked ? 1.8 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // شريط V أعلى اليمين
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: unlocked
                ? Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF146C43),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'نِلْتَه',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : const SizedBox(height: 18),
          ),

          // الميدالية
          Stack(
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  Icon(
                    Icons.bookmark,
                    size: 22,
                    color: unlocked
                        ? const Color(0xFFE59A1A)
                        : const Color(0xFFCFD4D0),
                  ),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: unlocked
                            ? [
                                _primaryColor,
                                _primaryColor.withValues(alpha: 0.75),
                              ]
                            : const [
                                Color(0xFFD9DDD9),
                                Color(0xFFBFC5C0),
                              ],
                      ),
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: (unlocked ? _primaryColor : Colors.grey)
                              .withValues(alpha: 0.25),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Icon(
                      badge.iconData,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ],
              ),
              if (!unlocked)
                const Positioned(
                  bottom: 0,
                  left: 0,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.lock,
                        size: 12, color: Color(0xFFB59A5B)),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),
          Text(
            badge.nameAr,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: unlocked
                  ? const Color(0xFF145235)
                  : const Color(0xFF6B7770),
            ),
          ),
          Text(
            badge.description,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF8A9790),
            ),
          ),
          const SizedBox(height: 8),
          if (unlocked)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF3DC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                '«أحبُّ الأعمال إلى الله أدومُها وإن قلّ»',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8C6214),
                ),
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: const Color(0xFFEAECE9),
                valueColor: const AlwaysStoppedAnimation(Color(0xFF2F8F5B)),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$target / $current',
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF8A9790),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}