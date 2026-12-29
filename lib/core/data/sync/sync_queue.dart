import 'package:flutter/foundation.dart';
import 'package:sohba/core/data/local/local_prefs.dart';

enum SyncOp { upsert, delete, rpc }

class SyncItem {
  final String id;

  /// Table name for [SyncOp.upsert]/[SyncOp.delete], or RPC name for [SyncOp.rpc].
  final String table;
  final SyncOp op;

  /// Row data for [SyncOp.upsert]/[SyncOp.delete], or RPC params for [SyncOp.rpc].
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final String? dedupeKey;
  int retries;
  String? lastError;

  SyncItem({
    required this.id,
    required this.table,
    required this.op,
    required this.payload,
    required this.createdAt,
    this.dedupeKey,
    this.retries = 0,
    this.lastError,
  });

  factory SyncItem.rpc({
    required String id,
    required String rpcName,
    required Map<String, dynamic> params,
    String? dedupeKey,
    DateTime? createdAt,
  }) =>
      SyncItem(
        id: id,
        table: rpcName,
        op: SyncOp.rpc,
        payload: params,
        dedupeKey: dedupeKey,
        createdAt: createdAt ?? DateTime.now(),
      );

  /// Convenience alias when [op] == [SyncOp.rpc].
  String get rpcName => table;

  Map<String, dynamic> toJson() => {
        'id': id,
        'table': table,
        'op': op.name,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
        if (dedupeKey != null) 'dedupe_key': dedupeKey,
        'retries': retries,
        if (lastError != null) 'last_error': lastError,
      };

  factory SyncItem.fromJson(Map<String, dynamic> j) => SyncItem(
        id: j['id'] as String,
        table: j['table'] as String,
        op: SyncOp.values.byName(j['op'] as String),
        payload: Map<String, dynamic>.from(j['payload'] as Map),
        createdAt: DateTime.parse(j['created_at'] as String),
        dedupeKey: j['dedupe_key'] as String?,
        retries: (j['retries'] as num?)?.toInt() ?? 0,
        lastError: j['last_error'] as String?,
      );
}

class SyncQueue {
  SyncQueue._();
  static final SyncQueue instance = SyncQueue._();

  static const int maxRetries = 5;
  static const int _maxDeadLetters = 100;
  static const _k = 'sync_queue_v1';
  static const _deadLetterKey = 'sync_dead_letter_v1';

  final _prefs = LocalPrefs.instance;

  Future<List<SyncItem>> _readList(String key) async {
    final raw = await _prefs.getJsonList(key);
    final items = <SyncItem>[];
    for (final entry in raw) {
      try {
        items.add(SyncItem.fromJson(entry));
      } catch (e) {
        debugPrint('SyncQueue skipping malformed entry in $key: $e');
      }
    }
    return items;
  }

  Future<void> _writeList(String key, List<SyncItem> items) async =>
      _prefs.setJsonList(key, items.map((e) => e.toJson()).toList());

  Future<void> enqueue(SyncItem item) async {
    final all = await _readList(_k);
    all.removeWhere((e) => _sameTarget(e, item));
    await _writeList(_k, [...all, item]);
  }

  Future<List<SyncItem>> peek({int limit = 50}) async {
    final all = await _readList(_k);

    final active = <SyncItem>[];
    final expired = <SyncItem>[];
    for (final item in all) {
      if (item.retries >= maxRetries) {
        expired.add(item);
      } else {
        active.add(item);
      }
    }

    if (expired.isNotEmpty) {
      await _writeList(_k, active);
      await _appendDeadLetters(expired);
    }

    active.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return active.take(limit).toList();
  }

  Future<void> markDone(String id) async {
    final all = await _readList(_k)..removeWhere((e) => e.id == id);
    await _writeList(_k, all);
  }

  /// Increments retry count for [id]. If retries reach [maxRetries], moves
  /// the item to the dead-letter queue and returns `true`.
  Future<bool> markFailed(String id, String error) async {
    final all = await _readList(_k);
    final remaining = <SyncItem>[];
    final dead = <SyncItem>[];
    bool deadLettered = false;

    for (final e in all) {
      if (e.id == id) {
        e.retries++;
        e.lastError = error;
        if (e.retries >= maxRetries) {
          dead.add(e);
          deadLettered = true;
        } else {
          remaining.add(e);
        }
      } else {
        remaining.add(e);
      }
    }

    await _writeList(_k, remaining);
    if (dead.isNotEmpty) {
      await _appendDeadLetters(dead);
    }
    return deadLettered;
  }

  /// Immediately moves an item to the dead-letter queue.
  Future<void> deadLetter(String id, String error) async {
    final all = await _readList(_k);
    final remaining = <SyncItem>[];
    final dead = <SyncItem>[];

    for (final e in all) {
      if (e.id == id) {
        e.lastError = error;
        dead.add(e);
      } else {
        remaining.add(e);
      }
    }

    await _writeList(_k, remaining);
    if (dead.isNotEmpty) {
      await _appendDeadLetters(dead);
    }
  }

  Future<List<SyncItem>> deadLetters() => _readList(_deadLetterKey);

  Future<void> clearDeadLetters() => _prefs.remove(_deadLetterKey);

  Future<void> _appendDeadLetters(List<SyncItem> items) async {
    final existing = await _readList(_deadLetterKey);
    final merged = [...existing, ...items];
    final trimmed = merged.length > _maxDeadLetters
        ? merged.sublist(merged.length - _maxDeadLetters)
        : merged;
    await _writeList(_deadLetterKey, trimmed);
  }

  static bool _sameTarget(SyncItem a, SyncItem b) {
    if (a.op != b.op || a.table != b.table) return false;
    if (b.dedupeKey != null) {
      return a.dedupeKey == b.dedupeKey;
    }
    if (b.payload['id'] != null) {
      return a.payload['id'] == b.payload['id'];
    }
    return a.id == b.id;
  }
}
