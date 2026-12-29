import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/data/local/local_prayer_store.dart';
import 'package:sohba/core/data/sync/sync_queue.dart';
import 'package:sohba/core/data/sync/sync_service.dart';
import 'prayer_engine.dart';
import 'prayer_log.dart';

class PrayerRepository {
  PrayerRepository([this._client]);

  final SupabaseClient? _client;
  final _local = LocalPrayerStore.instance;
  final _queue = SyncQueue.instance;

  SupabaseClient? _resolveClient() {
    if (_client != null) return _client;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<List<PrayerLog>> fetchForDate(DateTime date) => _local.forDate(date);

  Future<PrayerLog?> get(DateTime date, PrayerName prayer) =>
      _local.get(date, prayer);

  Future<void> save(PrayerLog log) async {
    await _local.save(log);

    // `prayer_logs` is SELECT-only under RLS (migration 013).
    // Queue the server-authoritative `record_prayer` RPC instead of a direct upsert.
    if (log.status != PrayerStatus.pending &&
        log.status != PrayerStatus.upcoming) {
      await _queue.enqueue(buildRecordPrayerSyncItem(log));
      SyncService.instance.kick();
    }
  }

  /// Builds a [SyncItem] targeting the server-authoritative `record_prayer` RPC
  /// (migrations 009, 013, 021).
  static SyncItem buildRecordPrayerSyncItem(PrayerLog log) {
    final timeline = PrayerEngine.computeTimeline(log.prayer, onDate: log.date);
    final adhan = timeline.adhan;
    final congOpen = timeline.congregationOpen;
    final congClose = timeline.congregationClose;
    final indClose = timeline.individualClose.isBefore(congClose)
        ? congClose
        : (timeline.individualClose.isAfter(timeline.qadaClose)
            ? timeline.qadaClose
            : timeline.individualClose);
    final qadaClose =
        timeline.qadaClose.isBefore(indClose) ? indClose : timeline.qadaClose;

    return SyncItem.rpc(
      id: 'record_prayer_${log.id}_${DateTime.now().microsecondsSinceEpoch}',
      rpcName: 'record_prayer',
      dedupeKey: log.id,
      params: {
        'p_user_id': log.userId,
        'p_prayer': log.prayer.name,
        'p_status': log.status.name,
        'p_date': _dateOnlyStr(log.date),
        'p_adhan': adhan.toUtc().toIso8601String(),
        'p_congregation_open': congOpen.toUtc().toIso8601String(),
        'p_congregation_close': congClose.toUtc().toIso8601String(),
        'p_individual_close': indClose.toUtc().toIso8601String(),
        'p_qada_close': qadaClose.toUtc().toIso8601String(),
        'p_bonus_multiplier': 1.0,
      },
    );
  }

  /// Local-only range read from [LocalPrayerStore].
  Future<List<PrayerLog>> getLogsInRange({
    required String userId,
    required DateTime from,
    required DateTime to,
  }) async {
    final all = await _local.all();
    final f = _dateOnly(from);
    final t = _dateOnly(to);
    return all.where((l) {
      if (l.userId != userId) return false;
      final d = _dateOnly(l.date);
      return !d.isBefore(f) && !d.isAfter(t);
    }).toList();
  }

  /// Fetches logs for `[from, to]` in a single Supabase query and caches them
  /// into [LocalPrayerStore], preserving any locally edited rows that are still
  /// queued in [SyncQueue]. Falls back transparently to [LocalPrayerStore] when
  /// offline or unreachable.
  Future<List<PrayerLog>> fetchLogsInRangeRemoteFirst({
    required String userId,
    required DateTime from,
    required DateTime to,
  }) async {
    final f = _dateOnly(from);
    final t = _dateOnly(to);
    final localLogs = await getLogsInRange(userId: userId, from: f, to: t);

    final client = _resolveClient();
    if (client == null) return localLogs;

    try {
      final raw = await client
          .from(AppConfig.tablePrayerLogs)
          .select(
            'id, user_id, date, prayer, status, hasanat, sayyiat, recorded_at',
          )
          .eq('user_id', userId)
          .gte('date', _dateOnlyStr(f))
          .lte('date', _dateOnlyStr(t))
          .timeout(const Duration(seconds: 10));

      final pending = await _queue.peek(limit: 100);
      final pendingIds = <String>{
        for (final item in pending)
          if (item.dedupeKey != null) item.dedupeKey!,
      };

      final merged = <String, PrayerLog>{
        for (final l in localLogs)
          '${_dateOnlyStr(l.date)}_${l.prayer.name}': l,
      };

      final toCache = <PrayerLog>[];
      for (final row in (raw as List<dynamic>)) {
        try {
          final remote = PrayerLog.fromJson(
            Map<String, dynamic>.from(row as Map),
          );
          final key = '${_dateOnlyStr(remote.date)}_${remote.prayer.name}';
          final existingLocal = merged[key];
          final hasPendingLocalWrite = pendingIds.contains(remote.id) ||
              (existingLocal != null && pendingIds.contains(existingLocal.id));

          if (!hasPendingLocalWrite) {
            merged[key] = remote;
            toCache.add(remote);
          }
        } catch (e) {
          debugPrint('PrayerRepository skipping malformed prayer_log row: $e');
        }
      }

      if (toCache.isNotEmpty) {
        await _local.saveAll(toCache);
      }

      return merged.values.toList();
    } catch (e) {
      debugPrint(
        'PrayerRepository.fetchLogsInRangeRemoteFirst offline fallback: $e',
      );
      return localLogs;
    }
  }

  /// Fetches the 7-day range `[weekStart .. weekStart + 6 days]` in a single
  /// Supabase query (with [LocalPrayerStore] offline cache fallback) and groups
  /// logs by normalized local date.
  Future<Map<DateTime, List<PrayerLog>>> fetchWeekLogs({
    required String userId,
    required DateTime weekStart,
  }) async {
    final start = _dateOnly(weekStart);
    final end = start.add(const Duration(days: 6));

    final logs = await fetchLogsInRangeRemoteFirst(
      userId: userId,
      from: start,
      to: end,
    );

    final grouped = <DateTime, List<PrayerLog>>{
      for (var i = 0; i < 7; i++) start.add(Duration(days: i)): <PrayerLog>[],
    };

    for (final log in logs) {
      final day = _dateOnly(log.date);
      grouped[day]?.add(log);
    }

    return grouped;
  }

  /// Local-only 7-day grouping for instantaneous initial paint before network.
  Future<Map<DateTime, List<PrayerLog>>> getLocalWeekLogs({
    required String userId,
    required DateTime weekStart,
  }) async {
    final start = _dateOnly(weekStart);
    final end = start.add(const Duration(days: 6));
    final logs = await getLogsInRange(userId: userId, from: start, to: end);

    final grouped = <DateTime, List<PrayerLog>>{
      for (var i = 0; i < 7; i++) start.add(Duration(days: i)): <PrayerLog>[],
    };

    for (final log in logs) {
      final day = _dateOnly(log.date);
      grouped[day]?.add(log);
    }

    return grouped;
  }

  /// Sweeps unlogged prayers locally and queues the server-authoritative
  /// `sweep_missed_prayers_for_user` RPC (migration 012).
  Future<int> sweepMissedPrayers({
    required String userId,
    DateTime? day,
  }) async {
    final targetDay =
        day ?? DateTime.now().subtract(const Duration(days: 1));
    final dayOnly = _dateOnly(targetDay);

    final existing = await _local.forDate(dayOnly);
    final logged = {for (final l in existing) l.prayer: l.status};

    var swept = 0;
    for (final p in PrayerName.values) {
      final s = logged[p];
      if (s == PrayerStatus.mosque ||
          s == PrayerStatus.congregation ||
          s == PrayerStatus.individual ||
          s == PrayerStatus.qada ||
          s == PrayerStatus.missed) {
        continue;
      }
      await _local.save(PrayerLog(
        id: PrayerLog.makeId(userId, dayOnly, p),
        userId: userId,
        date: dayOnly,
        prayer: p,
        status: PrayerStatus.missed,
        sayyiat: 200,
      ));
      swept++;
    }

    await _queue.enqueue(SyncItem.rpc(
      id: 'sweep_${userId}_${DateTime.now().microsecondsSinceEpoch}',
      rpcName: 'sweep_missed_prayers_for_user',
      dedupeKey: 'sweep_$userId',
      params: {'p_user_id': userId},
    ));
    SyncService.instance.kick();

    return swept;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _dateOnlyStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
