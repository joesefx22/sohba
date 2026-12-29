import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sync_queue.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  static const int maxRetries = SyncQueue.maxRetries;
  static const Duration _itemTimeout = Duration(seconds: 15);

  final _queue = SyncQueue.instance;
  final _client = Supabase.instance.client;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _retryTimer;
  Future<void>? _activeFlush;
  bool _busy = false;
  int _backoffSeconds = 30;

  void start() {
    _connSub?.cancel();
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final hasConnection = results.any((r) => r != ConnectivityResult.none);
      if (hasConnection) {
        _flush().catchError(
          (e) => debugPrint('SyncService connection-triggered flush error: $e'),
        );
      }
    });

    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _flush().catchError(
        (e) => debugPrint('SyncService periodic flush error: $e'),
      );
    });

    _flush().catchError(
      (e) => debugPrint('SyncService initial flush error: $e'),
    );
  }

  void stop() {
    _connSub?.cancel();
    _connSub = null;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void kick() {
    _flush().catchError(
      (e) => debugPrint('SyncService kick error: $e'),
    );
  }

  /// Runs or awaits the active flush pass so callers can observe updated
  /// server state immediately when online (returns cleanly when offline).
  Future<void> flushNow({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      final pending = _activeFlush ?? _flush();
      await pending.timeout(timeout);
    } catch (e) {
      debugPrint('SyncService.flushNow error: $e');
    }
  }

  Future<bool> _isOnline() async {
    try {
      final results = await Connectivity()
          .checkConnectivity()
          .timeout(const Duration(seconds: 2));
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<void> _executeItem(SyncItem item) async {
    switch (item.op) {
      case SyncOp.upsert:
        await _client
            .from(item.table)
            .upsert(item.payload)
            .timeout(_itemTimeout);
        break;
      case SyncOp.delete:
        await _client
            .from(item.table)
            .delete()
            .eq('id', item.payload['id'])
            .timeout(_itemTimeout);
        break;
      case SyncOp.rpc:
        await _client
            .rpc(item.rpcName, params: item.payload)
            .timeout(_itemTimeout);
        break;
    }
  }

  Future<void> _flush() {
    if (_busy && _activeFlush != null) return _activeFlush!;
    final future = _runFlush();
    _activeFlush = future;
    future.whenComplete(() {
      if (identical(_activeFlush, future)) {
        _activeFlush = null;
      }
    });
    return future;
  }

  Future<void> _runFlush() async {
    if (_busy) return;
    _busy = true;

    bool anySucceeded = false;
    bool anyFailed = false;

    try {
      if (!await _isOnline()) {
        return;
      }

      List<SyncItem> pending;
      try {
        pending = await _queue.peek(limit: 50);
      } catch (e, s) {
        debugPrint('SyncService queue read failed: $e\n$s');
        pending = const <SyncItem>[];
      }

      if (pending.isEmpty) {
        _backoffSeconds = 30;
        return;
      }

      for (final item in pending) {
        if (item.retries >= maxRetries) {
          await _queue.deadLetter(
            item.id,
            item.lastError ?? 'max_retries_exceeded',
          );
          debugPrint(
            'SyncService dead-lettered item ${item.id} (${item.op.name}:${item.table}) after ${item.retries} retries',
          );
          continue;
        }

        try {
          await _executeItem(item);
          await _queue.markDone(item.id);
          anySucceeded = true;
        } on SocketException catch (e) {
          // Device lost network mid-flush: do not burn retries on queued items.
          debugPrint('SyncService network dropped on ${item.id}: $e');
          anyFailed = true;
          break;
        } catch (e) {
          // Item-level failure (RLS, validation, expired window, etc.):
          // record failure, dead-letter at maxRetries, and continue so we
          // never cause head-of-line blocking for later items.
          anyFailed = true;
          debugPrint(
            'SyncService item ${item.id} (${item.op.name}:${item.table}) failed: $e',
          );
          try {
            final deadLettered =
                await _queue.markFailed(item.id, e.toString());
            if (deadLettered) {
              debugPrint(
                'SyncService moved permanently failing item ${item.id} to dead-letter queue (maxRetries=$maxRetries)',
              );
            }
          } catch (markErr) {
            debugPrint('SyncService markFailed error: $markErr');
          }
          continue;
        }
      }
    } catch (e, s) {
      debugPrint('SyncService._flush unexpected error: $e\n$s');
    } finally {
      _busy = false;
      _retryTimer?.cancel();
      if (anySucceeded || !anyFailed) {
        _backoffSeconds = 30;
      }
      final delay = _backoffSeconds.clamp(30, 300);
      _retryTimer = Timer(Duration(seconds: delay), () {
        _flush().catchError(
          (e) => debugPrint('SyncService backoff retry error: $e'),
        );
      });
      if (anyFailed && !anySucceeded) {
        _backoffSeconds = (delay * 2).clamp(30, 300);
      }
    }
  }
}
