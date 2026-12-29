import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

import 'group_provider.dart';
import 'leaderboard_provider.dart';

enum _RangePreset { week, month, custom }

class GroupCompetitionPage extends StatefulWidget {
  const GroupCompetitionPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<GroupCompetitionPage> createState() => _GroupCompetitionPageState();
}

class _GroupCompetitionPageState extends State<GroupCompetitionPage> {
  _RangePreset _preset = _RangePreset.week;
  late DateTimeRange _range;
  String? _loadedOrgId;

  @override
  void initState() {
    super.initState();
    _range = _presetRange(_RangePreset.week);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  DateTimeRange _presetRange(_RangePreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case _RangePreset.week:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
      case _RangePreset.month:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 29)),
          end: today,
        );
      case _RangePreset.custom:
        return _range;
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final orgId = context.read<GroupProvider>().organization?.id;
    _loadedOrgId = orgId;
    await context.read<LeaderboardProvider>().loadOrgGroups(
          startDate: _range.start,
          endDate: _range.end,
          orgId: (orgId != null && orgId.isNotEmpty) ? orgId : null,
        );
  }

  void _selectPreset(_RangePreset preset) {
    if (preset == _RangePreset.custom) {
      _pickRange();
      return;
    }
    setState(() {
      _preset = preset;
      _range = _presetRange(preset);
    });
    _load();
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: _range,
    );
    if (picked != null && mounted) {
      setState(() {
        _preset = _RangePreset.custom;
        _range = picked;
      });
      _load();
    }
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtAvg(double avg) {
    if (avg == avg.roundToDouble()) return avg.toInt().toString();
    return avg.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final group = context.watch<GroupProvider>();
    final leaderboard = context.watch<LeaderboardProvider>();
    final org = group.org;
    final myGroupId = group.group?['id'] as String?;

    if (org.id.isNotEmpty && org.id != _loadedOrgId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    final rows = leaderboard.orgGroupEntries;
    final loading = leaderboard.loadingOrgGroups;

    final body = loading && rows.isEmpty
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
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _presetControls(context, org),
                const SizedBox(height: 14),
                if (rows.isNotEmpty) ...[
                  _podium(context, rows.take(3).toList(), org, myGroupId),
                  const SizedBox(height: 16),
                ],
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'لا توجد بيانات لـ${org.groupPlural} في هذه الفترة',
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: p.textSecondary),
                      ),
                    ),
                  )
                else
                  ...rows.map(
                    (r) => _rowCard(
                      context,
                      r,
                      org: org,
                      isMyGroup: myGroupId != null && r.groupId == myGroupId,
                    ),
                  ),
              ],
            ),
          );

    if (widget.embedded) return body;

    return GlassScaffold(
      appBar: AppBar(
        title: Text('ترتيب ${org.groupPlural}'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range_rounded),
            tooltip: 'فترة مخصصة',
            onPressed: _pickRange,
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _presetControls(BuildContext context, OrganizationInfo org) {
    final p = context.sohba;
    final activeAccent = p.isDark ? p.gold : p.emerald;

    Widget chip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
      IconData? icon,
    }) {
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? activeAccent.withValues(alpha: p.isDark ? 0.22 : 0.14)
                    : p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? activeAccent : p.border,
                  width: selected ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 15,
                      color: selected
                          ? (p.isDark ? p.goldBright : p.emerald)
                          : p.textSecondary,
                    ),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected
                            ? (p.isDark ? p.goldBright : p.emerald)
                            : p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            chip(
              label: 'هذا الأسبوع',
              selected: _preset == _RangePreset.week,
              onTap: () => _selectPreset(_RangePreset.week),
            ),
            const SizedBox(width: 8),
            chip(
              label: 'هذا الشهر',
              selected: _preset == _RangePreset.month,
              onTap: () => _selectPreset(_RangePreset.month),
            ),
            const SizedBox(width: 8),
            chip(
              label: 'فترة مخصصة',
              icon: Icons.date_range_rounded,
              selected: _preset == _RangePreset.custom,
              onTap: _pickRange,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              Icons.balance_rounded,
              size: 14,
              color: p.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'الترتيب حسب متوسط نقاط ال${org.memberLabel} • ${_fmt(_range.start)} ← ${_fmt(_range.end)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  fontSize: 11,
                  color: p.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _rowCard(
    BuildContext context,
    GroupLeaderboardEntry r, {
    required OrganizationInfo org,
    required bool isMyGroup,
  }) {
    final p = context.sohba;
    final rankColor = r.rank <= 3 ? p.rankColor(r.rank) : p.emerald;
    final accent = isMyGroup ? p.emerald : (r.rank <= 3 ? rankColor : p.border);
    final avgText = _fmtAvg(r.avgPoints);

    return SohbaCard.accent(
      accent: accent,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 18,
      tintColor:
          isMyGroup ? p.emerald.withValues(alpha: p.isDark ? 0.14 : 0.08) : null,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withValues(alpha: 0.18),
              border: Border.all(
                color: rankColor.withValues(alpha: 0.7),
                width: 1.8,
              ),
            ),
            alignment: Alignment.center,
            child: r.rank <= 3
                ? Icon(_rankIcon(r.rank), color: rankColor, size: 20)
                : Text(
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        r.groupName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subtitle.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: isMyGroup
                              ? (p.isDark ? p.mint : p.emerald)
                              : p.textPrimary,
                        ),
                      ),
                    ),
                    if (isMyGroup) ...[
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
                          org.myGroupLabel,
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
                const SizedBox(height: 3),
                Text(
                  '${r.membersCount} ${org.memberLabel} • ${r.totalPoints} إجمالي • ${r.mosqueCount} مسجد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isMyGroup
                    ? p.emerald.withValues(alpha: 0.45)
                    : p.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  avgText,
                  style: AppText.numberSmall.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.goldBright,
                  ),
                ),
                Text(
                  'متوسط',
                  style: AppText.label.copyWith(
                    fontSize: 9.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _podium(
    BuildContext context,
    List<GroupLeaderboardEntry> top,
    OrganizationInfo org,
    String? myGroupId,
  ) {
    final p = context.sohba;

    Widget bar(GroupLeaderboardEntry? r, double h, Color c, String pos) {
      if (r == null) return const Expanded(child: SizedBox());
      final isMine = myGroupId != null && r.groupId == myGroupId;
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
                color: isMine
                    ? (p.isDark ? p.mint : p.emerald)
                    : p.textPrimary,
              ),
            ),
            Text(
              'متوسط ${_fmtAvg(r.avgPoints)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: p.goldBright,
              ),
            ),
            Text(
              '${r.membersCount} ${org.memberLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(
                fontSize: 10,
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
                border: isMine
                    ? Border.all(
                        color: p.isDark ? p.mint : p.emerald,
                        width: 1.5,
                      )
                    : null,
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
        constraints: const BoxConstraints(minHeight: 220),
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

  IconData _rankIcon(int rank) {
    switch (rank) {
      case 1:
        return Icons.workspace_premium;
      case 2:
        return Icons.military_tech;
      case 3:
        return Icons.emoji_events;
      default:
        return Icons.groups_rounded;
    }
  }
}
