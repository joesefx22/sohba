import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_alert.dart';
import 'package:sohba/features/lessons/daily_lesson.dart';

/// Repository for admin-facing operations: group alerts and daily lessons CRUD.
class AdminRepository {
  final SupabaseClient _client;

  AdminRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  // ============================================
  // ALERTS
  // ============================================

  Future<List<AdminAlert>> getUnresolvedAlerts(
    String groupId, {
    int limit = 50,
  }) async {
    final res = await _client
        .from('admin_alerts')
        .select()
        .eq('group_id', groupId)
        .eq('is_resolved', false)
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

  Future<List<DailyLesson>> getLessons() async {
    final res = await _client
        .from('daily_lessons')
        .select()
        .order('publish_date', ascending: false);

    return (res as List)
        .map((e) => DailyLesson.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Creates a new daily lesson using a standards-compliant RFC 4122 UUID v4
  /// (schema `daily_lessons.id` is `text primary key` without a DB default).
  Future<void> createLesson({
    required String title,
    String? videoUrl,
    String? audioUrl,
    int durationSeconds = 240,
    String? transcript,
    DateTime? publishDate,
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
