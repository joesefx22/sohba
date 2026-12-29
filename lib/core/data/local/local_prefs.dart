import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocalPrefs {
  LocalPrefs._();
  static final LocalPrefs instance = LocalPrefs._();

  static const _kCachedProfile = 'cached_profile_v1';
  static const _kCachedGroup = 'cached_group_v1';
  static const _kCachedGroupId = 'cached_group_id_v1';
  static const _kCachedOrganization = 'cached_organization_v1';
  static const _kCachedIsOrgAdmin = 'cached_is_org_admin_v1';
  static const _kCachedUserId = 'cached_user_id_v1';
  static const _kCachedBadgesCatalog = 'cached_badges_catalog_v1';
  static const _kCachedUserBadges = 'cached_user_badges_v1';
  static const _kCachedBadgeContext = 'cached_badge_context_v1';

  SharedPreferences? _prefs;
  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<Map<String, dynamic>?> getJson(String key) async {
    final raw = (await prefs).getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  Future<void> setJson(String key, Map<String, dynamic> value) async {
    await (await prefs).setString(key, jsonEncode(value));
  }

  Future<List<Map<String, dynamic>>> getJsonList(String key) async {
    final raw = (await prefs).getString(key);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> setJsonList(String key, List<Map<String, dynamic>> v) async {
    await (await prefs).setString(key, jsonEncode(v));
  }

  Future<String?> getString(String key) async => (await prefs).getString(key);
  Future<void> setString(String key, String v) async =>
      (await prefs).setString(key, v);
  Future<void> remove(String key) async => (await prefs).remove(key);

  // ============================================
  // OFFLINE BOOT CACHE (Profile & Group)
  // ============================================

  Future<void> saveCachedProfile(Map<String, dynamic> profile) async {
    final basic = <String, dynamic>{
      'id': profile['id'],
      'name': profile['name'],
      'avatar_url': profile['avatar_url'],
      'current_group_id': profile['current_group_id'],
      'is_admin': profile['is_admin'] == true,
      'total_hasanat': profile['total_hasanat'] ?? 0,
      'total_sayyiat_unrepented': profile['total_sayyiat_unrepented'] ?? 0,
      'current_streak': profile['current_streak'] ?? 0,
      'longest_streak': profile['longest_streak'] ?? 0,
      'is_locked': profile['is_locked'] == true,
      'locked_at': profile['locked_at'],
      'locked_reason': profile['locked_reason'],
      'locked_prayer': profile['locked_prayer'],
      'locked_date': profile['locked_date'],
    };

    await setJson(_kCachedProfile, basic);

    final userId = profile['id'] as String?;
    if (userId != null && userId.isNotEmpty) {
      await setString(_kCachedUserId, userId);
    }

    final groupId = profile['current_group_id'] as String?;
    if (groupId != null && groupId.isNotEmpty) {
      await setString(_kCachedGroupId, groupId);
    } else {
      await remove(_kCachedGroupId);
    }
  }

  Future<Map<String, dynamic>?> getCachedProfile({
    String? expectedUserId,
  }) async {
    final cached = await getJson(_kCachedProfile);
    if (cached == null) return null;
    if (expectedUserId != null && cached['id'] != expectedUserId) {
      return null;
    }
    return cached;
  }

  Future<void> saveCachedGroup(Map<String, dynamic> group) async {
    final basic = <String, dynamic>{
      'id': group['id'],
      'name': group['name'],
      'description': group['description'],
      'join_code': group['join_code'] ?? group['invite_code'],
      'invite_code': group['invite_code'] ?? group['join_code'],
      'organization_id': group['organization_id'],
      'created_by': group['created_by'],
    };
    await setJson(_kCachedGroup, basic);
    final gid = group['id'] as String?;
    if (gid != null && gid.isNotEmpty) {
      await setString(_kCachedGroupId, gid);
    }
  }

  Future<Map<String, dynamic>?> getCachedGroup() => getJson(_kCachedGroup);

  Future<void> clearCachedGroup() async {
    await remove(_kCachedGroup);
    await remove(_kCachedGroupId);
  }

  Future<void> saveCachedOrganization(Map<String, dynamic> org) =>
      setJson(_kCachedOrganization, org);

  Future<Map<String, dynamic>?> getCachedOrganization() =>
      getJson(_kCachedOrganization);

  Future<void> clearCachedOrganization() => remove(_kCachedOrganization);

  Future<void> saveCachedIsOrgAdmin(bool isOrgAdmin) async {
    await (await prefs).setBool(_kCachedIsOrgAdmin, isOrgAdmin);
  }

  Future<bool> getCachedIsOrgAdmin() async =>
      (await prefs).getBool(_kCachedIsOrgAdmin) ?? false;

  Future<String?> getCachedGroupId() => getString(_kCachedGroupId);

  Future<String?> getCachedUserId() => getString(_kCachedUserId);

  // ============================================
  // OFFLINE BADGE CATALOG & LIVE CONTEXT CACHE
  // ============================================

  Future<void> saveCachedBadges(List<Map<String, dynamic>> badges) =>
      setJsonList(_kCachedBadgesCatalog, badges);

  Future<List<Map<String, dynamic>>> getCachedBadges() =>
      getJsonList(_kCachedBadgesCatalog);

  Future<void> saveCachedUserBadges(
    String userId,
    List<Map<String, dynamic>> userBadges,
  ) =>
      setJson(_kCachedUserBadges, {
        'user_id': userId,
        'items': userBadges,
      });

  Future<List<Map<String, dynamic>>> getCachedUserBadges({
    String? expectedUserId,
  }) async {
    final wrapper = await getJson(_kCachedUserBadges);
    if (wrapper == null) return const [];
    if (expectedUserId != null && wrapper['user_id'] != expectedUserId) {
      return const [];
    }
    final items = wrapper['items'];
    if (items is List) {
      return items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<void> saveCachedBadgeContext(
    String userId,
    Map<String, dynamic> context,
  ) =>
      setJson(_kCachedBadgeContext, {
        'user_id': userId,
        'context': context,
      });

  Future<Map<String, dynamic>?> getCachedBadgeContext({
    String? expectedUserId,
  }) async {
    final wrapper = await getJson(_kCachedBadgeContext);
    if (wrapper == null) return null;
    if (expectedUserId != null && wrapper['user_id'] != expectedUserId) {
      return null;
    }
    final ctx = wrapper['context'];
    if (ctx is Map) return Map<String, dynamic>.from(ctx);
    return null;
  }

  Future<void> clearUserCache() async {
    await remove(_kCachedProfile);
    await remove(_kCachedGroup);
    await remove(_kCachedGroupId);
    await remove(_kCachedOrganization);
    await remove(_kCachedIsOrgAdmin);
    await remove(_kCachedUserId);
    await remove(_kCachedUserBadges);
    await remove(_kCachedBadgeContext);
  }
}
