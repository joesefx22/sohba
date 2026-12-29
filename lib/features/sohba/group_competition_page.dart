import 'package:flutter/material.dart';

import 'leaderboard_repository.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class GroupCompetitionPage extends StatefulWidget {
  const GroupCompetitionPage({super.key});

  @override
  State<GroupCompetitionPage> createState() => _GroupCompetitionPageState();
}

class _GroupCompetitionPageState extends State<GroupCompetitionPage> {
  late final LeaderboardRepository _repo;
  DateTimeRange _range = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 6)),
    end: DateTime.now(),
  );
  List<GroupLeaderboardEntry> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = LeaderboardRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _repo.getGroupsLeaderboard(
        startDate: _range.start,
        endDate: _range.end,
      );
      if (!mounted) return;
      setState(() {
        _rows = res;
        _loading = false;
      });
    } catch (e) {
      debugPrint('GroupCompetitionPage._load: $e');
      if (!mounted) return;
      setState(() {
        _rows = [];
        _loading = false;
      });
    }
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('منصة أوائل الفرق'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range_rounded),
            onPressed: _pickRange,
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: p.isDark ? p.goldBright : p.emerald,
              ),
            )
          : RefreshIndicator(
              color: p.isDark ? p.gold : p.emerald,
              backgroundColor: p.sheetSurface,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SohbaCard(
                    onTap: _pickRange,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    borderRadius: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'فترة المنافسة: ${_fmt(_range.start)} ← ${_fmt(_range.end)}',
                            style: AppText.body.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.edit_calendar_rounded,
                          color: p.isDark ? p.goldBright : p.emerald,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_rows.isNotEmpty)
                    _podium(context, _rows.take(3).toList()),
                  const SizedBox(height: 16),
                  if (_rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Text(
                          'لا توجد بيانات لهذه الفترة',
                          style: AppText.body.copyWith(color: p.textSecondary),
                        ),
                      ),
                    )
                  else
                    ..._rows.map((r) => _rowCard(context, r)),
                ],
              ),
            ),
    );
  }

  Widget _rowCard(BuildContext context, GroupLeaderboardEntry r) {
    final p = context.sohba;
    final rankColor = r.rank <= 3 ? p.rankColor(r.rank) : p.emerald;

    return SohbaCard.accent(
      accent: r.rank == 1 ? p.gold : p.emerald,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 18,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withValues(alpha: 0.18),
              border: Border.all(
                color: rankColor.withValues(alpha: 0.7),
                width: 1.8,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '${r.rank}',
              style: AppText.caption.copyWith(
                color: rankColor,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.groupName,
                  style: AppText.subtitle.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  '${r.membersCount} عضو • ${r.mosqueCount} صلاة مسجد',
                  style: AppText.caption.copyWith(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Text(
              '${r.totalPoints} حسنة',
              style: AppText.caption.copyWith(
                fontWeight: FontWeight.w800,
                color: p.isDark ? p.mint : p.emerald,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _podium(BuildContext context, List<GroupLeaderboardEntry> top) {
    final p = context.sohba;

    Widget bar(GroupLeaderboardEntry? r, double h, Color c, String pos) {
      if (r == null) return const Expanded(child: SizedBox());
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: c,
              child: Text(
                pos,
                style: AppText.caption.copyWith(
                  color: p.textOnAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              r.groupName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: p.textPrimary,
              ),
            ),
            Text(
              '${r.totalPoints} حسنة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(
                fontSize: 11,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    c.withValues(alpha: 0.90),
                    c.withValues(alpha: 0.45),
                  ],
                ),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
              ),
            ),
          ],
        ),
      );
    }

    return SohbaCard.featured(
      accent: p.gold,
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 205),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            bar(top.length > 1 ? top[1] : null, 82, p.rankColor(2), '2'),
            bar(top.isNotEmpty ? top[0] : null, 112, p.rankColor(1), '1'),
            bar(top.length > 2 ? top[2] : null, 64, p.rankColor(3), '3'),
          ],
        ),
      ),
    );
  }
}
