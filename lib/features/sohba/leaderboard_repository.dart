import 'package:supabase_flutter/supabase_flutter.dart';

class LeaderboardEntry {
  final String userId;
  final String displayName;
  final String? avatarUrl;
  final int currentStreak;
  final int weeklyPoints;
  final int rank;

  const LeaderboardEntry({
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    required this.currentStreak,
    required this.weeklyPoints,
    required this.rank,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      LeaderboardEntry(
        userId: j['user_id'] as String,
        displayName: j['display_name'] as String,
        avatarUrl: j['avatar_url'] as String?,
        currentStreak: (j['current_streak'] as num?)?.toInt() ?? 0,
        weeklyPoints: (j['weekly_points'] as num?)?.toInt() ?? 0,
        rank: (j['rank'] as num?)?.toInt() ?? 0,
      );
}

class GroupLeaderboardEntry {
  final String groupId;
  final String groupName;
  final int membersCount;
  final int mosqueCount;
  final int totalPoints;
  final double avgPoints;
  final int rank;

  const GroupLeaderboardEntry({
    required this.groupId,
    required this.groupName,
    required this.membersCount,
    required this.mosqueCount,
    required this.totalPoints,
    required this.avgPoints,
    required this.rank,
  });

  factory GroupLeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      GroupLeaderboardEntry(
        groupId: j['group_id'] as String,
        groupName: j['group_name'] as String? ?? '',
        membersCount: (j['members_count'] as num?)?.toInt() ?? 0,
        mosqueCount: (j['mosque_count'] as num?)?.toInt() ?? 0,
        totalPoints: (j['total_points'] as num?)?.toInt() ?? 0,
        avgPoints: (j['avg_points'] as num?)?.toDouble() ?? 0.0,
        rank: (j['rank'] as num?)?.toInt() ?? 0,
      );
}

/// Repository for weekly individual and multi-group leaderboards.
class LeaderboardRepository {
  final SupabaseClient _client;

  LeaderboardRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  Future<List<LeaderboardEntry>> getWeekly({int limit = 50}) async {
    final res = await _client.rpc(
      'get_leaderboard_weekly',
      params: {'p_limit': limit},
    );
    return (res as List)
        .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> setShowInLeaderboard({
    required String userId,
    required bool show,
  }) async {
    await _client
        .from('profiles')
        .update({'show_in_leaderboard': show})
        .eq('id', userId);
  }

  Future<List<GroupLeaderboardEntry>> getGroupsLeaderboard({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final res = await _client.rpc(
      'get_groups_leaderboard',
      params: {
        'p_start_date': _fmt(startDate),
        'p_end_date': _fmt(endDate),
      },
    );
    return (res as List)
        .map((e) => GroupLeaderboardEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
