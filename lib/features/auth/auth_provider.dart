import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prefs.dart';
import 'auth_repository.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// Result of a signup attempt.
///
/// - [success]: account created (session present → user logged in).
/// - [error]: something failed, check [AuthProvider.error].
enum SignUpResult { success, error }

class AuthProvider extends ChangeNotifier {
  late final AuthRepository _repo;
  AuthStatus _status = AuthStatus.unknown;
  Map<String, dynamic>? _profile;
  String? _error;

  AuthProvider() {
    _repo = AuthRepository(Supabase.instance.client);
  }

  AuthStatus get status => _status;
  User? get user => _repo.currentUser;
  Map<String, dynamic>? get profile => _profile;
  String? get error => _error;
  bool get isLoggedIn => _status == AuthStatus.authenticated;

  String get displayName => (_profile?['name'] as String?) ?? 'طالب';
  String? get currentGroupId => _profile?['current_group_id'] as String?;

  /// App-level (system) admin from `profiles.is_admin`.
  bool get isSystemAdmin => (_profile?['is_admin'] as bool?) == true;

  /// Called from main.dart — sets up listener + initial state.
  void init() {
    _repo.authStateChanges.listen((state) {
      if (state.session != null) {
        _status = AuthStatus.authenticated;
        _loadProfile();
      } else {
        _status = AuthStatus.unauthenticated;
        _profile = null;
        notifyListeners();
      }
    });

    if (_repo.isAuthenticated) {
      _status = AuthStatus.authenticated;
      _loadProfile();
    } else {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  /// Hydrates basic profile from [LocalPrefs] so offline startup succeeds.
  Future<bool> loadCachedProfile(String userId) async {
    if (_profile != null && _profile!['id'] == userId) return true;
    final cached = await LocalPrefs.instance.getCachedProfile(
      expectedUserId: userId,
    );
    if (cached != null) {
      _profile = cached;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> _loadProfile() async {
    final u = _repo.currentUser;
    if (u == null) return;

    // Hydrate cached profile immediately for offline availability.
    if (_profile == null) {
      await loadCachedProfile(u.id);
    }

    try {
      final fresh = await _repo.getProfile(u.id);
      if (fresh != null) {
        _profile = fresh;
        await LocalPrefs.instance.saveCachedProfile(fresh);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('AuthProvider._loadProfile error: $e');
    }
  }

  // ============================================
  // SIGN UP — يعتمد على إلغاء تأكيد البريد في Supabase
  // ============================================
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    _error = null;
    try {
      final res = await _repo.signUp(
        email: email,
        password: password,
        name: name,
      );

      if (res.session != null || res.user != null) {
        await _loadProfile();
        return SignUpResult.success;
      }

      return SignUpResult.success;
    } on AuthException catch (e) {
      _error = _translateAuthError(e.message);
      notifyListeners();
      return SignUpResult.error;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return SignUpResult.error;
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _error = null;
    try {
      await _repo.signIn(email: email, password: password);
      await _loadProfile();
      return true;
    } on AuthException catch (e) {
      _error = _translateAuthError(e.message);
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    try {
      await _repo.resetPassword(email);
      return true;
    } on AuthException catch (e) {
      _error = _translateAuthError(e.message);
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    await LocalPrefs.instance.clearUserCache();
    _profile = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> refreshProfile() => _loadProfile();

  void clearError() {
    _error = null;
    notifyListeners();
  }

  // ============================================
  // ERROR TRANSLATION
  // ============================================
  String _translateAuthError(String raw) {
    final lower = raw.toLowerCase();

    if (lower.contains('email not confirmed') ||
        lower.contains('not confirmed')) {
      return 'لم يتم تأكيد البريد الإلكتروني — راجع صندوق الوارد';
    }
    if (lower.contains('invalid login') ||
        lower.contains('invalid credentials')) {
      return 'البريد أو كلمة المرور غير صحيحة';
    }
    if (lower.contains('already registered') ||
        lower.contains('user already exists')) {
      return 'البريد مسجل بالفعل — جرّب تسجيل الدخول';
    }
    if (lower.contains('password should be') ||
        lower.contains('password is too short')) {
      return 'كلمة المرور ضعيفة (6 أحرف على الأقل)';
    }
    if (lower.contains('unable to validate email') ||
        lower.contains('invalid email') ||
        (lower.contains('email address') && lower.contains('invalid'))) {
      return 'البريد الإلكتروني غير صالح';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'محاولات كثيرة — انتظر قليلًا ثم أعد المحاولة';
    }
    if (lower.contains('network') || lower.contains('socket')) {
      return 'تحقق من اتصالك بالإنترنت';
    }

    return raw;
  }
}
