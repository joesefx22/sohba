import 'package:supabase_flutter/supabase_flutter.dart';

import 'organization_info.dart';

/// Result returned by [GroupRepository.joinGroupByCode].
class JoinGroupResult {
  final Map<String, dynamic> group;
  final OrganizationInfo? organization;

  const JoinGroupResult({
    required this.group,
    this.organization,
  });
}

/// Repository for multi-tenant organization & group CRUD and membership.
class GroupRepository {
  final SupabaseClient _client;
  GroupRepository(this._client);

  /// Join a class / team / group using its 6-character uppercase [code]
  /// via the server-authoritative `join_group_by_code` RPC.
  Future<JoinGroupResult> joinGroupByCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw Exception('يرجى إدخال كود الانضمام');
    }

    final raw = await _client.rpc(
      'join_group_by_code',
      params: {'p_code': normalized},
    );

    if (raw is! Map) {
      throw Exception('استجابة غير متوقعة من الخادم');
    }
    final data = Map<String, dynamic>.from(raw);

    Map<String, dynamic> groupMap;
    if (data['group'] is Map) {
      groupMap = Map<String, dynamic>.from(data['group'] as Map);
    } else {
      groupMap = {
        'id': data['group_id'],
        'name': data['group_name'],
        'description': data['description'],
        'join_code': data['join_code'],
        'invite_code': data['join_code'],
        'organization_id': data['organization_id'],
      };
    }

    OrganizationInfo? org;
    if (data['organization'] is Map) {
      org = OrganizationInfo.fromJson(
        Map<String, dynamic>.from(data['organization'] as Map),
      );
    } else if (data['organization_id'] != null) {
      org = OrganizationInfo(
        id: data['organization_id'] as String,
        name: (data['organization_name'] as String?) ?? '',
        type: (data['organization_type'] as String?) ?? 'general',
      );
    }

    return JoinGroupResult(group: groupMap, organization: org);
  }

  /// Create a new group inside an organization via `create_group_in_org` RPC
  /// (Org Admin / System Admin only) and join the creator as group admin.
  Future<Map<String, dynamic>> createGroup({
    required String name,
    required String userId,
    String? description,
    String? organizationId,
  }) async {
    final raw = await _client.rpc(
      'create_group_in_org',
      params: {
        'p_name': name.trim(),
        'p_description':
            (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
        'p_org_id': organizationId,
      },
    );

    if (raw is! Map) {
      throw Exception('فشل إنشاء المجموعة');
    }
    final group = Map<String, dynamic>.from(raw);
    final groupId = group['id'] as String;

    // Leave previous memberships so user belongs cleanly to one group
    await _client
        .from('group_members')
        .delete()
        .eq('user_id', userId)
        .neq('group_id', groupId);

    // Add creator as admin of the new group
    await _client.from('group_members').upsert({
      'group_id': groupId,
      'user_id': userId,
      'role': 'admin',
    });

    // Point profile to this group
    await _client
        .from('profiles')
        .update({'current_group_id': groupId})
        .eq('id', userId);

    return group;
  }

  /// Admin: create a group inside an organization without joining it.
  Future<Map<String, dynamic>> adminCreateGroup({
    required String name,
    String? description,
    String? organizationId,
  }) async {
    final raw = await _client.rpc(
      'create_group_in_org',
      params: {
        'p_name': name.trim(),
        'p_description':
            (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
        'p_org_id': organizationId,
      },
    );
    if (raw is! Map) {
      throw Exception('فشل إنشاء المجموعة');
    }
    return Map<String, dynamic>.from(raw);
  }

  /// Get the current group of a user (with metadata including join_code & org).
  Future<Map<String, dynamic>?> getMyGroup(String userId) async {
    final profile = await _client
        .from('profiles')
        .select('current_group_id')
        .eq('id', userId)
        .maybeSingle();

    if (profile == null || profile['current_group_id'] == null) return null;

    final group = await _client
        .from('groups')
        .select()
        .eq('id', profile['current_group_id'])
        .maybeSingle();

    return group;
  }

  /// Fetch an organization by ID.
  Future<OrganizationInfo?> getOrganizationById(String orgId) async {
    if (orgId.isEmpty) return null;
    final res = await _client
        .from('organizations')
        .select('id, name, type')
        .eq('id', orgId)
        .maybeSingle();
    if (res == null) return null;
    return OrganizationInfo.fromJson(res);
  }

  /// Fetch all organization IDs where [userId] is an organization admin.
  Future<List<String>> getAdminOrganizationIds(String userId) async {
    final res = await _client
        .from('organization_admins')
        .select('organization_id')
        .eq('user_id', userId)
        .order('created_at', ascending: true);

    return (res as List)
        .map((e) => (e as Map<String, dynamic>)['organization_id'] as String?)
        .whereType<String>()
        .toList();
  }

  /// Check whether [userId] is an admin of [orgId].
  Future<bool> isOrgAdmin({
    required String userId,
    required String orgId,
  }) async {
    if (orgId.isEmpty) return false;
    final res = await _client
        .from('organization_admins')
        .select('organization_id')
        .eq('user_id', userId)
        .eq('organization_id', orgId)
        .maybeSingle();
    return res != null;
  }

  /// All members of a group with profile info.
  Future<List<Map<String, dynamic>>> getGroupMembers(String groupId) async {
    final res = await _client
        .from('group_members')
        .select('''
          role,
          joined_at,
          user_id,
          profiles:user_id (id, name, avatar_url, iman, current_streak, total_hasanat)
        ''')
        .eq('group_id', groupId);

    final list = (res as List).cast<Map<String, dynamic>>();
    list.sort((a, b) {
      final aIman = (a['profiles']?['iman'] ?? 0) as num;
      final bIman = (b['profiles']?['iman'] ?? 0) as num;
      return bIman.compareTo(aIman);
    });
    return list;
  }

  /// Realtime stream of members for a group.
  Stream<List<Map<String, dynamic>>> streamGroupMembers(String groupId) {
    return _client
        .from('group_members')
        .stream(primaryKey: ['group_id', 'user_id'])
        .eq('group_id', groupId)
        .map((rows) => rows.cast<Map<String, dynamic>>());
  }

  /// Leave a group cleanly so the user can rejoin another class/team by code.
  Future<void> leaveGroup({
    required String groupId,
    required String userId,
  }) async {
    await _client
        .from('group_members')
        .delete()
        .eq('group_id', groupId)
        .eq('user_id', userId);

    await _client
        .from('profiles')
        .update({'current_group_id': null})
        .eq('id', userId);
  }
}
