import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'daily_lesson.dart';

class DailyLessonService {
  DailyLessonService._();

  /// Loads org-scoped daily lessons via `get_org_daily_lessons(p_limit)` RPC,
  /// falling back gracefully to direct table query if the RPC is unavailable.
  static Future<List<DailyLesson>> orgLessons({int limit = 30}) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'get_org_daily_lessons',
        params: {'p_limit': limit},
      );
      return (res as List)
          .map((e) => DailyLesson.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('DailyLessonService.orgLessons RPC fallback: $e');
      final today = DateTime.now();
      final todayStr =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      final res = await Supabase.instance.client
          .from('daily_lessons')
          .select()
          .lte('publish_date', todayStr)
          .order('publish_date', ascending: false)
          .limit(limit);
      return (res as List)
          .map((e) => DailyLesson.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
  }

  static Future<DailyLesson?> todayLesson() async {
    final list = await orgLessons(limit: 1);
    return list.isEmpty ? null : list.first;
  }

  static Future<void> markListened({
    required String userId,
    required String lessonId,
  }) async {
    await Supabase.instance.client.from('user_lesson_logs').upsert({
      'user_id': userId,
      'lesson_id': lessonId,
      'listened_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<bool> hasListened({
    required String userId,
    required String lessonId,
  }) async {
    final res = await Supabase.instance.client
        .from('user_lesson_logs')
        .select('lesson_id')
        .eq('user_id', userId)
        .eq('lesson_id', lessonId)
        .maybeSingle();
    return res != null;
  }

  /// Fetches all lesson IDs already marked as listened by [userId].
  static Future<Set<String>> listenedLessonIds(String userId) async {
    final res = await Supabase.instance.client
        .from('user_lesson_logs')
        .select('lesson_id')
        .eq('user_id', userId);
    return (res as List)
        .map((e) => (e as Map<String, dynamic>)['lesson_id'] as String?)
        .whereType<String>()
        .toSet();
  }
}
