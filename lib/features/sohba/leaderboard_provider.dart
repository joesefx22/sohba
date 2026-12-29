import 'package:flutter/foundation.dart';

import 'leaderboard_repository.dart';

export 'leaderboard_repository.dart'
    show GroupMemberLeaderboardEntry, GroupLeaderboardEntry;

class LeaderboardProvider extends ChangeNotifier {
  late final LeaderboardRepository _repo;

  List<GroupMemberLeaderboardEntry> _memberEntries = [];
  bool _loadingMembers = false;
  String? _membersError;

  List<GroupLeaderboardEntry> _orgGroupEntries = [];
  bool _loadingOrgGroups = false;
  String? _orgGroupsError;

  LeaderboardProvider([LeaderboardRepository? repo]) {
    _repo = repo ?? LeaderboardRepository();
  }

  List<GroupMemberLeaderboardEntry> get memberEntries =>
      List.unmodifiable(_memberEntries);
  bool get loadingMembers => _loadingMembers;
  String? get membersError => _membersError;

  List<GroupLeaderboardEntry> get orgGroupEntries =>
      List.unmodifiable(_orgGroupEntries);
  bool get loadingOrgGroups => _loadingOrgGroups;
  String? get orgGroupsError => _orgGroupsError;

  Future<void> loadGroupMembers({String? groupId}) async {
    _loadingMembers = true;
    _membersError = null;
    notifyListeners();
    try {
      _memberEntries = await _repo.getGroupMembersLeaderboard(groupId: groupId);
    } catch (e) {
      _membersError = e.toString();
      debugPrint('LeaderboardProvider.loadGroupMembers: $e');
    } finally {
      _loadingMembers = false;
      notifyListeners();
    }
  }

  Future<void> loadOrgGroups({
    required DateTime startDate,
    required DateTime endDate,
    String? orgId,
  }) async {
    _loadingOrgGroups = true;
    _orgGroupsError = null;
    notifyListeners();
    try {
      _orgGroupEntries = await _repo.getOrgGroupsLeaderboard(
        startDate: startDate,
        endDate: endDate,
        orgId: orgId,
      );
    } catch (e) {
      _orgGroupsError = e.toString();
      debugPrint('LeaderboardProvider.loadOrgGroups: $e');
    } finally {
      _loadingOrgGroups = false;
      notifyListeners();
    }
  }

  void clear() {
    _memberEntries = [];
    _orgGroupEntries = [];
    _membersError = null;
    _orgGroupsError = null;
    notifyListeners();
  }
}
