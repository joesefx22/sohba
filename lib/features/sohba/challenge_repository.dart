import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'challenge.dart';

/// Repository for org-isolated group and multi-group challenges.
class ChallengeRepository {
  final SupabaseClient _client;

  ChallengeRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  /// Fetches active challenges for [groupId] (including org-level multi-group
  /// challenges that include [groupId] via `challenge_groups`).
  Future<List<Challenge>> getForGroup(
    String groupId, {
    String? organizationId,
  }) async {
    final linkedRes = await _client
        .from('challenge_groups')
        .select('challenge_id')
        .eq('group_id', groupId);

    final linkedIds = (linkedRes as List)
        .map((e) => (e as Map<String, dynamic>)['challenge_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();

    var query = _client.from('challenges').select();

    if (linkedIds.isNotEmpty) {
      query = query.or('group_id.eq.$groupId,id.in.(${linkedIds.join(',')})');
    } else {
      query = query.eq('group_id', groupId);
    }

    if (organizationId != null && organizationId.isNotEmpty) {
      query = query.eq('organization_id', organizationId);
    }

    final res = await query
        .gte('ends_at', _todayStr())
        .order('starts_at');

    return (res as List)
        .map((e) => Challenge.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ChallengeParticipant>> getParticipants(String challengeId) async {
    final res = await _client
        .from('challenge_participants')
        .select()
        .eq('challenge_id', challengeId);

    return (res as List)
        .map((e) => ChallengeParticipant.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Challenge> create({
    required String groupId,
    required String userId,
    required String title,
    required String type,
    required int targetDays,
    String? organizationId,
  }) async {
    final now = DateTime.now();
    final ends = now.add(Duration(days: targetDays));
    final payload = <String, dynamic>{
      'group_id': groupId,
      'created_by': userId,
      'title': title.trim(),
      'type': type,
      'target_days': targetDays,
      'starts_at': _todayStr(),
      'ends_at': _dateStr(ends),
    };
    if (organizationId != null && organizationId.isNotEmpty) {
      payload['organization_id'] = organizationId;
    }

    final res = await _client
        .from('challenges')
        .insert(payload)
        .select()
        .single();

    return Challenge.fromJson(res);
  }

  /// Creates an org-isolated multi-group challenge via
  /// `create_multi_group_challenge` RPC (Org Admin or System Admin).
  Future<String?> createMultiGroup({
    required String title,
    required String type,
    required String dailyTime,
    required int targetDays,
    required List<String> groupIds,
  }) async {
    final res = await _client.rpc(
      'create_multi_group_challenge',
      params: {
        'p_title': title.trim(),
        'p_type': type,
        'p_daily_time': dailyTime,
        'p_target_days': targetDays,
        'p_group_ids': groupIds,
      },
    );
    return res as String?;
  }

  Future<void> join({
    required String challengeId,
    required String userId,
  }) async {
    await _client.from('challenge_participants').upsert({
      'challenge_id': challengeId,
      'user_id': userId,
      'progress': 0,
    });
  }

  /// Finalizes a challenge and notifies participants via
  /// `finalize_challenge_and_notify` RPC (Org Admin or System Admin).
  Future<String> finalizeAndNotify(String challengeId) async {
    final res = await _client.rpc(
      'finalize_challenge_and_notify',
      params: {'p_challenge_id': challengeId},
    );
    return (res as String?) ?? 'لا يوجد مشاركون';
  }

  /// Lists groups within the caller's organization for multi-group challenge selection.
  Future<List<Map<String, dynamic>>> getAvailableGroups({
    String? organizationId,
  }) async {
    var query = _client.from('groups').select('id, name, organization_id');
    if (organizationId != null && organizationId.isNotEmpty) {
      query = query.eq('organization_id', organizationId);
    }
    final res = await query.order('name');
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Server-authoritative, idempotent per day.
  Future<int> advanceOnPrayer({
    required String userId,
    required String prayer,
  }) async {
    try {
      final res = await _client.rpc(
        'advance_challenge',
        params: {
          'p_user_id': userId,
          'p_prayer': prayer,
        },
      );
      return (res as num).toInt();
    } catch (e) {
      debugPrint('ChallengeRepository.advanceOnPrayer: $e');
      return 0;
    }
  }

  static String _todayStr() => _dateStr(DateTime.now());

  static String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
