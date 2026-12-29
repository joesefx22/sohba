import 'package:supabase_flutter/supabase_flutter.dart';

/// Entry returned by `get_group_members_leaderboard(p_group_id)`.
class GroupMemberLeaderboardEntry {
  final String userId;
  final String name;
  final String? avatarUrl;
  final String role;
  final int currentStreak;
  final int fajrStreak;
  final int totalHasanat;
  final int weeklyPoints;
  final int rank;

  const GroupMemberLeaderboardEntry({
    required this.userId,
    required this.name,
    this.avatarUrl,
    required this.role,
    required this.currentStreak,
    required this.fajrStreak,
    required this.totalHasanat,
    required this.weeklyPoints,
    required this.rank,
  });

  factory GroupMemberLeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      GroupMemberLeaderboardEntry(
        userId: j['user_id'] as String,
        name: ((j['name'] as String?)?.trim().isNotEmpty ?? false)
            ? (j['name'] as String).trim()
            : 'عضو',
        avatarUrl: j['avatar_url'] as String?,
        role: (j['role'] as String?) ?? 'member',
        currentStreak: (j['current_streak'] as num?)?.toInt() ?? 0,
        fajrStreak: (j['fajr_streak'] as num?)?.toInt() ?? 0,
        totalHasanat: (j['total_hasanat'] as num?)?.toInt() ?? 0,
        weeklyPoints: (j['weekly_points'] as num?)?.toInt() ?? 0,
        rank: (j['rank'] as num?)?.toInt() ?? 0,
      );
}

/// Entry returned by `get_org_groups_leaderboard(p_start_date, p_end_date, p_org_id)`.
class GroupLeaderboardEntry {
  final String groupId;
  final String groupName;
  final String? joinCode;
  final int membersCount;
  final int mosqueCount;
  final int totalPoints;
  final double avgPoints;
  final int rank;

  const GroupLeaderboardEntry({
    required this.groupId,
    required this.groupName,
    this.joinCode,
    required this.membersCount,
    required this.mosqueCount,
    required this.totalPoints,
    required this.avgPoints,
    required this.rank,
  });

  factory GroupLeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      GroupLeaderboardEntry(
        groupId: j['group_id'] as String,
        groupName: (j['group_name'] as String?)?.trim() ?? '',
        joinCode: j['join_code'] as String?,
        membersCount: (j['members_count'] as num?)?.toInt() ?? 0,
        mosqueCount: (j['mosque_count'] as num?)?.toInt() ?? 0,
        totalPoints: (j['total_points'] as num?)?.toInt() ?? 0,
        avgPoints: (j['avg_points'] as num?)?.toDouble() ?? 0.0,
        rank: (j['rank'] as num?)?.toInt() ?? 0,
      );
}

/// Repository for strictly org-isolated group-member and org-group leaderboards.
class LeaderboardRepository {
  final SupabaseClient _client;

  LeaderboardRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  /// Members leaderboard inside a single group (`get_group_members_leaderboard`).
  Future<List<GroupMemberLeaderboardEntry>> getGroupMembersLeaderboard({
    String? groupId,
  }) async {
    final params = <String, dynamic>{};
    if (groupId != null && groupId.isNotEmpty) {
      params['p_group_id'] = groupId;
    }

    final res = await _client.rpc(
      'get_group_members_leaderboard',
      params: params,
    );
    return (res as List)
        .map(
          (e) => GroupMemberLeaderboardEntry.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  /// Org-isolated inter-group leaderboard ordered by `avg_points`
  /// (`get_org_groups_leaderboard`).
  Future<List<GroupLeaderboardEntry>> getOrgGroupsLeaderboard({
    required DateTime startDate,
    required DateTime endDate,
    String? orgId,
  }) async {
    final params = <String, dynamic>{
      'p_start_date': _fmt(startDate),
      'p_end_date': _fmt(endDate),
    };
    if (orgId != null && orgId.isNotEmpty) {
      params['p_org_id'] = orgId;
    }

    final res = await _client.rpc(
      'get_org_groups_leaderboard',
      params: params,
    );
    return (res as List)
        .map(
          (e) => GroupLeaderboardEntry.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
