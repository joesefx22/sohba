import 'package:flutter/foundation.dart';

import 'leaderboard_repository.dart';

export 'leaderboard_repository.dart'
    show LeaderboardEntry, GroupLeaderboardEntry;

class LeaderboardProvider extends ChangeNotifier {
  late final LeaderboardRepository _repo;
  List<LeaderboardEntry> _entries = [];
  bool _loading = false;
  String? _error;

  LeaderboardProvider([LeaderboardRepository? repo]) {
    _repo = repo ?? LeaderboardRepository();
  }

  List<LeaderboardEntry> get entries => List.unmodifiable(_entries);
  bool get loading => _loading;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _entries = await _repo.getWeekly(limit: 50);
    } catch (e) {
      _error = e.toString();
      debugPrint('LeaderboardProvider.load: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setShowInLeaderboard({
    required String userId,
    required bool show,
  }) async {
    await _repo.setShowInLeaderboard(userId: userId, show: show);
    await load();
  }
}
