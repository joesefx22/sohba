import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository for Supabase Auth + profile operations.
class AuthRepository {
  final SupabaseClient _client;
  AuthRepository(this._client);

  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;
  bool get isAuthenticated => currentUser != null;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Sign up with email + password.
  ///
  /// The DB trigger `handle_new_user` creates the profile row.
  /// If email confirmation is enabled, `response.session` will be null
  /// and the user must confirm before logging in.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim()},
    );

    // If session exists (confirmation disabled), ensure profile exists.
    // Trigger normally handles this, but upsert is a safe fallback.
    final createdUser = response.user;
    if (createdUser != null && response.session != null) {
      try {
        await _client.from('profiles').upsert({
          'id': createdUser.id,
          'name': name.trim(),
        });
      } catch (_) {
        // Trigger already created it — ignore.
      }
    }
    return response;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> resetPassword(String email) {
    return _client.auth.resetPasswordForEmail(email.trim());
  }

  /// Resend signup confirmation email.
  Future<void> resendConfirmationEmail(String email) {
    return _client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
    );
  }

  Future<Map<String, dynamic>?> getProfile(String userId) async {
    final res = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return res;
  }

  Future<void> updateProfile({
    required String userId,
    String? name,
    String? avatarUrl,
  }) async {
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (name != null) updates['name'] = name;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

    await _client.from('profiles').update(updates).eq('id', userId);
  }
}