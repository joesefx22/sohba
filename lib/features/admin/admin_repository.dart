import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/features/lessons/daily_lesson.dart';
import 'package:sohba/features/sohba/organization_info.dart';

import 'admin_alert.dart';

/// Lightweight summary of a group/class/team inside an organization.
class OrgGroupSummary {
  final String id;
  final String name;
  final String? description;
  final String joinCode;
  final String? organizationId;
  final int membersCount;
  final DateTime? createdAt;

  const OrgGroupSummary({
    required this.id,
    required this.name,
    this.description,
    required this.joinCode,
    this.organizationId,
    this.membersCount = 0,
    this.createdAt,
  });

  factory OrgGroupSummary.fromJson(
    Map<String, dynamic> j, {
    int? membersCountOverride,
  }) {
    final code = ((j['join_code'] as String?) ??
            (j['invite_code'] as String?) ??
            '')
        .trim()
        .toUpperCase();
    return OrgGroupSummary(
      id: j['id'] as String,
      name: (j['name'] as String?)?.trim() ?? '',
      description: j['description'] as String?,
      joinCode: code,
      organizationId: j['organization_id'] as String?,
      membersCount: membersCountOverride ??
          (j['members_count'] as num?)?.toInt() ??
          0,
      createdAt: j['created_at'] != null
          ? DateTime.tryParse(j['created_at'].toString())
          : null,
    );
  }
}

/// Repository for 3-tier admin operations: organizations, groups, alerts, and lessons.
class AdminRepository {
  final SupabaseClient _client;

  AdminRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  // ============================================
  // ORGANIZATIONS & ORG GROUPS (Phase 7 RPCs)
  // ============================================

  /// Lists organizations visible to the caller (all for System Admin; own for Org Admin).
  Future<List<OrganizationInfo>> listOrganizations() async {
    final res = await _client
        .from('organizations')
        .select('id, name, type')
        .order('created_at', ascending: true);

    return (res as List)
        .map(
          (e) => OrganizationInfo.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  /// System Admin only: creates a new organization via `create_organization` RPC.
  Future<OrganizationInfo> createOrganization({
    required String name,
    required String type,
  }) async {
    final raw = await _client.rpc(
      'create_organization',
      params: {
        'p_name': name.trim(),
        'p_type': type.trim().toLowerCase(),
      },
    );
    if (raw is! Map) {
      throw Exception('فشل إنشاء الجهة');
    }
    return OrganizationInfo.fromJson(Map<String, dynamic>.from(raw));
  }

  /// System Admin only: assigns an Org Admin by email via `assign_org_admin` RPC.
  Future<Map<String, dynamic>> assignOrgAdmin({
    required String orgId,
    required String email,
  }) async {
    final raw = await _client.rpc(
      'assign_org_admin',
      params: {
        'p_org_id': orgId,
        'p_email': email.trim(),
      },
    );
    if (raw is! Map) {
      throw Exception('فشل تعيين مشرف الجهة');
    }
    return Map<String, dynamic>.from(raw);
  }

  /// Org Admin / System Admin: lists all groups in [orgId] with accurate member counts.
  Future<List<OrgGroupSummary>> listOrgGroups(String orgId) async {
    final groupsRes = await _client
        .from('groups')
        .select('id, name, description, join_code, invite_code, organization_id, created_at')
        .eq('organization_id', orgId)
        .order('name', ascending: true);

    final groupRows = (groupsRes as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (groupRows.isEmpty) return const [];

    final groupIds = groupRows
        .map((g) => g['id'] as String?)
        .whereType<String>()
        .toList();

    final counts = <String, int>{};
    if (groupIds.isNotEmpty) {
      final membersRes = await _client
          .from('group_members')
          .select('group_id')
          .inFilter('group_id', groupIds);

      for (final row in (membersRes as List)) {
        final gid = (row as Map)['group_id'] as String?;
        if (gid != null) {
          counts[gid] = (counts[gid] ?? 0) + 1;
        }
      }
    }

    return groupRows
        .map(
          (g) => OrgGroupSummary.fromJson(
            g,
            membersCountOverride: counts[g['id'] as String] ?? 0,
          ),
        )
        .toList();
  }

  /// Org Admin / System Admin: creates a group inside [orgId] via `create_group_in_org` RPC,
  /// auto-generating a unique 6-character uppercase `join_code`.
  Future<OrgGroupSummary> createGroupInOrg({
    required String name,
    String? description,
    String? orgId,
  }) async {
    final raw = await _client.rpc(
      'create_group_in_org',
      params: {
        'p_name': name.trim(),
        'p_description':
            (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
        'p_org_id': orgId,
      },
    );
    if (raw is! Map) {
      throw Exception('فشل إنشاء المجموعة');
    }
    return OrgGroupSummary.fromJson(
      Map<String, dynamic>.from(raw),
      membersCountOverride: 0,
    );
  }

  // ============================================
  // ALERTS
  // ============================================

  Future<List<AdminAlert>> getUnresolvedAlerts({
    String? groupId,
    String? organizationId,
    int limit = 50,
  }) async {
    var query = _client.from('admin_alerts').select().eq('is_resolved', false);

    if (groupId != null && groupId.isNotEmpty) {
      query = query.eq('group_id', groupId);
    } else if (organizationId != null && organizationId.isNotEmpty) {
      query = query.eq('organization_id', organizationId);
    }

    final res = await query
        .order('created_at', ascending: false)
        .limit(limit);

    return (res as List)
        .map((e) => AdminAlert.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> resolveAlert(
    String alertId, {
    String? resolvedBy,
  }) async {
    final payload = <String, dynamic>{
      'is_resolved': true,
      'resolved_at': DateTime.now().toIso8601String(),
    };
    if (resolvedBy != null) {
      payload['resolved_by'] = resolvedBy;
    }

    await _client.from('admin_alerts').update(payload).eq('id', alertId);
  }

  // ============================================
  // DAILY LESSONS
  // ============================================

  Future<List<DailyLesson>> getLessons({String? organizationId}) async {
    var query = _client.from('daily_lessons').select();
    if (organizationId != null && organizationId.isNotEmpty) {
      query = query.or('organization_id.is.null,organization_id.eq.$organizationId');
    }
    final res = await query.order('publish_date', ascending: false);

    return (res as List)
        .map((e) => DailyLesson.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Creates a new daily lesson using a standards-compliant RFC 4122 UUID v4
  /// (schema `daily_lessons.id` is `text primary key` without a DB default).
  ///
  /// Pass [organizationId] to scope the lesson to an organization, or `null`
  /// for a global lesson (System Admin only).
  Future<void> createLesson({
    required String title,
    String? videoUrl,
    String? audioUrl,
    int durationSeconds = 240,
    String? transcript,
    DateTime? publishDate,
    String? organizationId,
  }) async {
    final date = publishDate ?? DateTime.now();
    await _client.from('daily_lessons').insert({
      'id': _generateUuidV4(),
      'title': title.trim(),
      'video_url':
          (videoUrl == null || videoUrl.trim().isEmpty) ? null : videoUrl.trim(),
      'audio_url':
          (audioUrl == null || audioUrl.trim().isEmpty) ? null : audioUrl.trim(),
      'duration_seconds': durationSeconds,
      'transcript': (transcript == null || transcript.trim().isEmpty)
          ? null
          : transcript.trim(),
      'publish_date': _dateOnly(date),
      'organization_id':
          (organizationId == null || organizationId.trim().isEmpty)
              ? null
              : organizationId.trim(),
    });
  }

  Future<void> deleteLesson(String lessonId) async {
    await _client.from('daily_lessons').delete().eq('id', lessonId);
  }

  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _generateUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10xx

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }
}
