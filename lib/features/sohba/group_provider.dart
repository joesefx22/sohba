import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prefs.dart';
import 'group_repository.dart';
import 'organization_info.dart';

export 'organization_info.dart';

class GroupProvider extends ChangeNotifier {
  late final GroupRepository _repo;
  Map<String, dynamic>? _group;
  OrganizationInfo? _organization;
  List<String> _adminOrgIds = [];
  bool _isOrgAdmin = false;
  String? _currentUserId;
  List<Map<String, dynamic>> _members = [];
  StreamSubscription? _membersSub;
  bool _loading = false;
  String? _error;

  GroupProvider() {
    _repo = GroupRepository(Supabase.instance.client);
  }

  Map<String, dynamic>? get group => _group;
  OrganizationInfo? get organization => _organization;

  /// Non-null organization metadata (falls back to `'general'` Arabic labels).
  OrganizationInfo get org =>
      _organization ?? OrganizationInfo.generalFallback;

  /// Uppercase 6-character join code for the active group, if available.
  String? get joinCode {
    final code = (_group?['join_code'] as String?) ??
        (_group?['invite_code'] as String?);
    if (code == null || code.trim().isEmpty) return null;
    return code.trim().toUpperCase();
  }

  /// Organization-level admin from `organization_admins`.
  bool get isOrgAdmin => _isOrgAdmin;

  /// Organization ID managed by this Org Admin (preferring the active org).
  String? get managedOrgId {
    if (_organization != null &&
        _organization!.id.isNotEmpty &&
        _adminOrgIds.contains(_organization!.id)) {
      return _organization!.id;
    }
    if (_adminOrgIds.isNotEmpty) return _adminOrgIds.first;
    if (_isOrgAdmin && _organization != null && _organization!.id.isNotEmpty) {
      return _organization!.id;
    }
    return null;
  }

  List<Map<String, dynamic>> get members => List.unmodifiable(_members);
  bool get loading => _loading;
  bool get isLoading => _loading;
  String? get error => _error;
  bool get hasGroup => _group != null;

  /// Group-level admin from `group_members.role == 'admin'` in the current group.
  bool get isGroupAdmin {
    final myId = _currentUserId ?? Supabase.instance.client.auth.currentUser?.id;
    if (myId == null) return false;
    final me = _members.firstWhere(
      (m) => m['user_id'] == myId,
      orElse: () => {},
    );
    return me['role'] == 'admin';
  }

  /// Hydrates cached group, organization, and org-admin status for offline boot.
  Future<bool> loadCachedGroup() async {
    bool hydrated = _group != null;

    if (_organization == null) {
      final cachedOrg = await LocalPrefs.instance.getCachedOrganization();
      if (cachedOrg != null && (cachedOrg['id'] as String?)?.isNotEmpty == true) {
        _organization = OrganizationInfo.fromJson(cachedOrg);
      }
    }

    final cachedIsOrgAdmin = await LocalPrefs.instance.getCachedIsOrgAdmin();
    if (cachedIsOrgAdmin && !_isOrgAdmin) {
      _isOrgAdmin = true;
    }

    if (_group == null) {
      final cachedGroup = await LocalPrefs.instance.getCachedGroup();
      if (cachedGroup != null && cachedGroup['id'] != null) {
        _group = cachedGroup;
        hydrated = true;
      } else {
        final cachedGroupId = await LocalPrefs.instance.getCachedGroupId();
        if (cachedGroupId != null && cachedGroupId.isNotEmpty) {
          _group = {'id': cachedGroupId, 'name': ''};
          hydrated = true;
        }
      }
    }

    if (hydrated || _organization != null || _isOrgAdmin) {
      notifyListeners();
    }
    return hydrated;
  }

  Future<void> loadForUser(String userId) async {
    _currentUserId = userId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait<dynamic>([
        _repo.getMyGroup(userId),
        _repo.getAdminOrganizationIds(userId).catchError((_) => <String>[]),
      ]);

      final fetchedGroup = results[0] as Map<String, dynamic>?;
      final adminOrgIds = results[1] as List<String>;

      _group = fetchedGroup;
      _adminOrgIds = adminOrgIds;

      final groupOrgId = _group?['organization_id'] as String?;
      final targetOrgId = groupOrgId ??
          (adminOrgIds.isNotEmpty ? adminOrgIds.first : null);

      if (targetOrgId != null && targetOrgId.isNotEmpty) {
        _organization = await _repo.getOrganizationById(targetOrgId);
      } else {
        _organization = null;
      }

      if (groupOrgId != null && groupOrgId.isNotEmpty) {
        _isOrgAdmin = adminOrgIds.contains(groupOrgId);
      } else {
        _isOrgAdmin = adminOrgIds.isNotEmpty;
      }

      await LocalPrefs.instance.saveCachedIsOrgAdmin(_isOrgAdmin);
      if (_organization != null) {
        await LocalPrefs.instance
            .saveCachedOrganization(_organization!.toJson());
      } else {
        await LocalPrefs.instance.clearCachedOrganization();
      }

      if (_group != null) {
        await LocalPrefs.instance.saveCachedGroup(_group!);
        await _refreshMembers();
        _subscribe(_group!['id'] as String);
      } else {
        _membersSub?.cancel();
        _membersSub = null;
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

  /// Join a class / team / group by its 6-character code (`join_group_by_code`).
  Future<bool> joinGroupByCode(String code) async {
    _error = null;
    try {
      final result = await _repo.joinGroupByCode(code);
      _group = result.group;
      _organization = result.organization;

      final uid =
          _currentUserId ?? Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        _currentUserId = uid;
        _adminOrgIds = await _repo
            .getAdminOrganizationIds(uid)
            .catchError((_) => _adminOrgIds);
      }

      final orgId = _organization?.id ?? (_group?['organization_id'] as String?);
      if (_organization == null && orgId != null && orgId.isNotEmpty) {
        _organization = await _repo.getOrganizationById(orgId);
      }

      _isOrgAdmin = orgId != null && _adminOrgIds.contains(orgId);

      await LocalPrefs.instance.saveCachedGroup(_group!);
      await LocalPrefs.instance.saveCachedIsOrgAdmin(_isOrgAdmin);
      if (_organization != null) {
        await LocalPrefs.instance
            .saveCachedOrganization(_organization!.toJson());
      } else {
        await LocalPrefs.instance.clearCachedOrganization();
      }

      await _refreshMembers();
      _subscribe(_group!['id'] as String);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      debugPrint('GroupProvider.joinGroupByCode: $e');
      notifyListeners();
      return false;
    }
  }

  /// Org Admin / System Admin creates a group and joins as group admin.
  Future<bool> createGroup({
    required String name,
    required String userId,
    String? description,
    String? organizationId,
  }) async {
    _currentUserId = userId;
    _error = null;
    try {
      final targetOrgId = organizationId ?? managedOrgId ?? _organization?.id;
      _group = await _repo.createGroup(
        name: name,
        userId: userId,
        description: description,
        organizationId: targetOrgId,
      );
      if (_group != null) {
        await LocalPrefs.instance.saveCachedGroup(_group!);
        final orgId = _group!['organization_id'] as String?;
        if (orgId != null && orgId.isNotEmpty) {
          _organization = await _repo.getOrganizationById(orgId);
          if (_organization != null) {
            await LocalPrefs.instance
                .saveCachedOrganization(_organization!.toJson());
          }
          _isOrgAdmin = _adminOrgIds.contains(orgId);
          await LocalPrefs.instance.saveCachedIsOrgAdmin(_isOrgAdmin);
        }
        await _refreshMembers();
        _subscribe(_group!['id'] as String);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      debugPrint('GroupProvider.createGroup: $e');
      notifyListeners();
      return false;
    }
  }

  /// Admin creates a group inside an organization without joining it.
  Future<Map<String, dynamic>?> adminCreateGroup({
    required String name,
    String? description,
    String? organizationId,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final created = await _repo.adminCreateGroup(
        name: name,
        description: description,
        organizationId: organizationId ?? managedOrgId ?? _organization?.id,
      );
      _loading = false;
      notifyListeners();
      return created;
    } catch (e) {
      _error = _friendlyError(e);
      _loading = false;
      notifyListeners();
      return null;
    }
  }

  /// Leaves the current group cleanly so the user can join another by code.
  Future<void> leaveGroup(String userId) async {
    final groupId = _group?['id'] as String?;
    if (groupId == null) return;
    try {
      await _repo.leaveGroup(
        groupId: groupId,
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

      // Retain org context only if the user is an Org Admin.
      if (_adminOrgIds.isNotEmpty) {
        _isOrgAdmin = true;
        _organization = await _repo
            .getOrganizationById(_adminOrgIds.first)
            .catchError((_) => _organization);
        if (_organization != null) {
          await LocalPrefs.instance
              .saveCachedOrganization(_organization!.toJson());
        }
      } else {
        _isOrgAdmin = false;
        _organization = null;
        await LocalPrefs.instance.clearCachedOrganization();
        await LocalPrefs.instance.saveCachedIsOrgAdmin(false);
      }

      notifyListeners();
    }
  }

  /// Resets in-memory state on sign-out.
  void reset() {
    _membersSub?.cancel();
    _membersSub = null;
    _group = null;
    _organization = null;
    _adminOrgIds = [];
    _isOrgAdmin = false;
    _currentUserId = null;
    _members = [];
    _error = null;
    notifyListeners();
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
        return 'هذا الاسم مستخدم بالفعل داخل المؤسسة';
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
