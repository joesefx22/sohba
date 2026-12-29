import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/data/sync/sync_queue.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  final _queue = SyncQueue.instance;
  final _client = Supabase.instance.client;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _retryTimer;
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

  Future<void> _flush() async {
    if (_busy) return;
    _busy = true;

    try {
      List<SyncItem> pending;
      try {
        pending = await _queue.peek(limit: 50);
      } catch (e, s) {
        // بيانات محلية تالفة أو SharedPreferences غير متاح — لا نرمي
        debugPrint('SyncService queue read failed: $e\n$s');
        pending = const <SyncItem>[];
      }

      if (pending.isEmpty) {
        _backoffSeconds = 30;
        return;
      }

      for (final item in pending) {
        try {
          switch (item.op) {
            case SyncOp.upsert:
              await _client.from(item.table).upsert(item.payload);
              break;
            case SyncOp.delete:
              await _client
                  .from(item.table)
                  .delete()
                  .eq('id', item.payload['id']);
              break;
          }
          await _queue.markDone(item.id);
          _backoffSeconds = 30;
        } catch (e) {
          debugPrint('SyncService item ${item.id} failed: $e');
          try {
            await _queue.markFailed(item.id, e.toString());
          } catch (markErr) {
            debugPrint('SyncService markFailed error: $markErr');
          }
          break; // اخرج من الحلقة — الشبكة غالباً واقعة
        }
      }
    } catch (e, s) {
      // شبكة أمان أخيرة: أي استثناء غير متوقع ما يكسرش التطبيق
      debugPrint('SyncService._flush unexpected error: $e\n$s');
    } finally {
      _busy = false;
      _retryTimer?.cancel();
      final delay = _backoffSeconds.clamp(30, 300);
      _retryTimer = Timer(Duration(seconds: delay), () {
        _flush().catchError(
          (e) => debugPrint('SyncService backoff retry error: $e'),
        );
      });
      _backoffSeconds = (delay * 2).clamp(30, 300);
    }
  }
}