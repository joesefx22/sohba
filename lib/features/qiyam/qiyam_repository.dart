import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/features/prayer/prayer_log.dart';
import 'qiyam_log.dart';

/// Authoritative repository for Qiyam, Duha, and Sunnah daily logs
/// backed by RPCs from migrations 007, 019, and 021.
class QiyamRepository {
  final SupabaseClient _client;

  QiyamRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  /// Fetch today's (or [date]'s) qiyam/duha/sunnah record.
  Future<QiyamLog?> getForDate({
    required String userId,
    DateTime? date,
  }) async {
    final target = date ?? DateTime.now();
    final targetKey = _dateOnly(target);
    final res = await _client.rpc(
      'get_qiyam_range',
      params: {'p_user_id': userId, 'p_days': 1},
    );

    for (final raw in (res as List)) {
      final row = Map<String, dynamic>.from(raw as Map);
      if (row['date'] == targetKey) {
        return QiyamLog.fromJson(row);
      }
    }
    return null;
  }

  /// Fetch last [days] days of qiyam logs keyed by `YYYY-MM-DD`.
  Future<Map<String, Map<String, dynamic>>> getRange({
    required String userId,
    int days = 30,
  }) async {
    final res = await _client.rpc('get_qiyam_range', params: {
      'p_user_id': userId,
      'p_days': days,
    });

    final map = <String, Map<String, dynamic>>{};
    for (final raw in (res as List)) {
      final row = Map<String, dynamic>.from(raw as Map);
      final date = row['date'] as String;
      map[date] = QiyamLog.fromJson(row).toBadgeMap();
    }
    return map;
  }

  /// Log qiyam garden flags (Shaf+Witr, Dua, Qiyam) via `log_qiyam_garden`.
  Future<void> logGarden({
    required String userId,
    DateTime? date,
    bool? shafWitr,
    bool? duaDone,
    bool? qiyamPrayed,
  }) async {
    final d = date ?? DateTime.now();
    await _client.rpc('log_qiyam_garden', params: {
      'p_user_id': userId,
      'p_date': _dateOnly(d),
      'p_shaf_witr': shafWitr,
      'p_dua_done': duaDone,
      'p_qiyam_prayed': qiyamPrayed,
    });
  }

  /// Log Duha prayer via `log_duha` (awards hasanat server-side).
  Future<void> logDuha({
    required String userId,
    DateTime? date,
  }) async {
    final d = date ?? DateTime.now();
    await _client.rpc('log_duha', params: {
      'p_user_id': userId,
      'p_date': _dateOnly(d),
    });
  }

  /// Log per-prayer Sunnah rakats (0, 2, 4, or 6) via `log_sunnah`.
  /// Returns the integer hasanat earned for this prayer's sunnah.
  Future<int> logSunnah({
    required String userId,
    required PrayerName prayer,
    required int rakat,
    DateTime? date,
  }) async {
    final d = date ?? DateTime.now();
    final res = await _client.rpc('log_sunnah', params: {
      'p_user_id': userId,
      'p_prayer': prayer.name,
      'p_rakat': rakat,
      'p_date': _dateOnly(d),
    });
    if (res is Map && res['hasanat'] is num) {
      return (res['hasanat'] as num).toInt();
    }
    return (rakat ~/ 2) * 20;
  }

  /// Update granular qiyam_logs columns directly via `log_qiyam`.
  Future<void> log({
    required String userId,
    DateTime? date,
    bool? witr,
    bool? shaf,
    bool? duha,
    int? sunnahRakat,
    int? tahajjudRakat,
    int? duaCount,
  }) async {
    final d = date ?? DateTime.now();
    await _client.rpc('log_qiyam', params: {
      'p_user_id': userId,
      'p_date': _dateOnly(d),
      'p_witr': witr,
      'p_shaf': shaf,
      'p_duha': duha,
      'p_sunnah_rakat': sunnahRakat,
      'p_tahajjud_rakat': tahajjudRakat,
      'p_dua_count': duaCount,
    });
  }

  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
