import 'package:flutter/foundation.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/data/local/local_prayer_store.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'lock_service.dart';
import 'lock_state.dart';

class LockProvider extends ChangeNotifier {
  LockState _state = const LockState();
  List<PrayerLog> _missedPrayers = const [];
  bool _loadingMissed = false;

  LockState get state => _state;
  bool get isLocked => _state.isLocked;
  List<PrayerLog> get missedPrayers => List.unmodifiable(_missedPrayers);
  bool get loadingMissed => _loadingMissed;

  int get totalSayyiatPenalty {
    if (_missedPrayers.isNotEmpty) {
      return _missedPrayers.fold<int>(
        0,
        (sum, log) =>
            sum +
            (log.sayyiat > 0 ? log.sayyiat : AppConfig.sayyiatPerMissedPrayer),
      );
    }
    return _state.isLocked ? AppConfig.sayyiatPerMissedPrayer : 0;
  }

  void syncFromProfile(Map<String, dynamic>? profile) {
    _state = LockService.readFrom(profile);
    if (!_state.isLocked) {
      _missedPrayers = const [];
    }
    notifyListeners();
  }

  Future<void> loadFromServer(String userId) async {
    try {
      _state = await LockService.fetchProfileLockState(userId);
      if (_state.isLocked) {
        _loadingMissed = true;
        notifyListeners();
        _missedPrayers = await LockService.fetchUnrepentedMissedPrayers(userId);
        _loadingMissed = false;
      } else {
        _missedPrayers = const [];
      }
      notifyListeners();
    } catch (e) {
      _loadingMissed = false;
      debugPrint('LockProvider.loadFromServer: $e');
    }
  }

  Future<void> loadMissedPrayers(String userId) async {
    if (!_state.isLocked || _loadingMissed) return;
    _loadingMissed = true;
    notifyListeners();
    try {
      _missedPrayers = await LockService.fetchUnrepentedMissedPrayers(userId);
    } catch (e) {
      debugPrint('LockProvider.loadMissedPrayers: $e');
    } finally {
      _loadingMissed = false;
      notifyListeners();
    }
  }

  /// Calls server-authoritative `complete_qada_and_unlock` RPC, converts local
  /// [LocalPrayerStore] missed rows to [PrayerStatus.qada], and clears lock state.
  Future<Map<String, dynamic>> completeQadaAndUnlock(
    String userId, {
    List<String>? prayerLogIds,
  }) async {
    final result = await LockService.completeQadaAndUnlock(
      userId: userId,
      prayerLogIds: prayerLogIds,
    );

    await _markLocalMissedAsQada(
      userId: userId,
      prayerLogIds: prayerLogIds,
    );

    _state = const LockState();
    _missedPrayers = const [];
    notifyListeners();
    return result;
  }

  /// Backward-compatible alias for [completeQadaAndUnlock].
  Future<void> unlock(String userId) async {
    await completeQadaAndUnlock(userId);
  }

  Future<void> _markLocalMissedAsQada({
    required String userId,
    List<String>? prayerLogIds,
  }) async {
    try {
      final store = LocalPrayerStore.instance;
      final filterIds =
          (prayerLogIds != null && prayerLogIds.isNotEmpty)
              ? prayerLogIds.toSet()
              : null;
      final now = DateTime.now();

      final toUpdate = <String, PrayerLog>{};

      for (final log in _missedPrayers) {
        if (filterIds != null && !filterIds.contains(log.id)) continue;
        toUpdate[log.id] = log.copyWith(
          status: PrayerStatus.qada,
          hasanat: 0,
          sayyiat: 0,
          recordedAt: now,
        );
      }

      final localAll = await store.all();
      for (final log in localAll) {
        if (log.userId != userId || log.status != PrayerStatus.missed) continue;
        if (filterIds != null && !filterIds.contains(log.id)) continue;
        toUpdate[log.id] = log.copyWith(
          status: PrayerStatus.qada,
          hasanat: 0,
          sayyiat: 0,
          recordedAt: now,
        );
      }

      if (toUpdate.isNotEmpty) {
        await store.saveAll(toUpdate.values.toList());
      }
    } catch (e) {
      debugPrint('LockProvider._markLocalMissedAsQada: $e');
    }
  }
}
