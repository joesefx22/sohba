import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prefs.dart';
import 'group_repository.dart';

class GroupProvider extends ChangeNotifier {
  late final GroupRepository _repo;
  Map<String, dynamic>? _group;
  List<Map<String, dynamic>> _members = [];
  StreamSubscription? _membersSub;
  bool _loading = false;
  String? _error;

  GroupProvider() {
    _repo = GroupRepository(Supabase.instance.client);
  }

  Map<String, dynamic>? get group => _group;
  List<Map<String, dynamic>> get members => List.unmodifiable(_members);
  bool get loading => _loading;
  bool get isLoading => _loading;
  String? get error => _error;
  bool get hasGroup => _group != null;

  /// Group-level admin from `group_members.role == 'admin'` in the current group.
  bool get isGroupAdmin {
    final myId = Supabase.instance.client.auth.currentUser?.id;
    if (myId == null) return false;
    final me = _members.firstWhere(
      (m) => m['user_id'] == myId,
      orElse: () => {},
    );
    return me['role'] == 'admin';
  }

  /// Hydrates cached group/groupId from [LocalPrefs] for offline boot.
  Future<bool> loadCachedGroup() async {
    if (_group != null) return true;
    final cachedGroup = await LocalPrefs.instance.getCachedGroup();
    if (cachedGroup != null && cachedGroup['id'] != null) {
      _group = cachedGroup;
      notifyListeners();
      return true;
    }
    final cachedGroupId = await LocalPrefs.instance.getCachedGroupId();
    if (cachedGroupId != null && cachedGroupId.isNotEmpty) {
      _group = {'id': cachedGroupId, 'name': ''};
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> loadForUser(String userId) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await _repo.getMyGroup(userId);
      _group = fetched;
      if (_group != null) {
        await LocalPrefs.instance.saveCachedGroup(_group!);
        await _refreshMembers();
        _subscribe(_group!['id'] as String);
      } else {
        _members = [];
        await LocalPrefs.instance.clearCachedGroup();
      }
    } catch (e) {
      _error = _friendlyError(e);
      debugPrint('GroupProvider.loadForUser: $e');
      await loadCachedGroup();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> createGroup({
    required String name,
    required String userId,
    String? description,
  }) async {
    _error = null;
    try {
      _group = await _repo.createGroup(
        name: name,
        userId: userId,
        description: description,
      );
      if (_group != null) {
        await LocalPrefs.instance.saveCachedGroup(_group!);
      }
      await _refreshMembers();
      _subscribe(_group!['id'] as String);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      debugPrint('GroupProvider.createGroup: $e');
      notifyListeners();
      return false;
    }
  }

  /// Admin creates a group without joining it.
  Future<bool> adminCreateGroup({
    required String name,
    required String userId,
    String? description,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      await _repo.adminCreateGroup(
        name: name,
        userId: userId,
        description: description,
      );
      _loading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  /// Join by name only — no invite code.
  Future<bool> joinGroup({
    required String name,
    required String userId,
  }) async {
    _error = null;
    try {
      _group = await _repo.joinGroup(
        name: name,
        userId: userId,
      );
      if (_group != null) {
        await LocalPrefs.instance.saveCachedGroup(_group!);
      }
      await _refreshMembers();
      _subscribe(_group!['id'] as String);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      debugPrint('GroupProvider.joinGroup: $e');
      notifyListeners();
      return false;
    }
  }

  Future<void> leaveGroup(String userId) async {
    if (_group == null) return;
    try {
      await _repo.leaveGroup(
        groupId: _group!['id'] as String,
        userId: userId,
      );
    } catch (e) {
      debugPrint('GroupProvider.leaveGroup: $e');
    } finally {
      await LocalPrefs.instance.clearCachedGroup();
      _membersSub?.cancel();
      _membersSub = null;
      _group = null;
      _members = [];
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (_group == null) return;
    await _refreshMembers();
    notifyListeners();
  }

  Future<void> _refreshMembers() async {
    if (_group == null) return;
    try {
      _members = await _repo.getGroupMembers(_group!['id'] as String);
    } catch (e) {
      debugPrint('GroupProvider._refreshMembers: $e');
    }
  }

  void _subscribe(String groupId) {
    _membersSub?.cancel();
    _membersSub = _repo.streamGroupMembers(groupId).listen(
      (_) async {
        await _refreshMembers();
        if (_group != null) notifyListeners();
      },
      onError: (e) {
        debugPrint('GroupProvider realtime error: $e');
      },
    );
  }

  /// Convert raw errors to friendly Arabic messages.
  String _friendlyError(Object e) {
    final raw = e.toString();
    final lower = raw.toLowerCase();

    if (raw.startsWith('Exception: ')) {
      return raw.substring('Exception: '.length);
    }

    if (e is PostgrestException) {
      if (e.code == '23505') {
        return 'اسم المجموعة مستخدم بالفعل';
      }
      if (e.code == '23503' || e.code == '42501') {
        return 'تعذّر إتمام العملية — تحقق من صلاحياتك';
      }
      return e.message;
    }

    if (lower.contains('network') || lower.contains('socket')) {
      return 'تحقق من اتصالك بالإنترنت';
    }

    return raw;
  }

  @override
  void dispose() {
    _membersSub?.cancel();
    super.dispose();
  }
}
