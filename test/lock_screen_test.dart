import 'package:flutter/material.dart' hide LockState;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/lock/lock_provider.dart';
import 'package:sohba/features/lock/lock_screen.dart';
import 'package:sohba/features/lock/lock_state.dart';

class _MockAuthProvider extends Mock implements AuthProvider {}

class _MockUser extends Mock implements User {}

class _FakeLockProvider extends LockProvider {
  _FakeLockProvider(this._fakeState);

  LockState _fakeState;
  String? unlockedUserId;

  @override
  LockState get state => _fakeState;

  @override
  bool get isLocked => _fakeState.isLocked;

  @override
  Future<void> unlock(String userId) async {
    unlockedUserId = userId;
    _fakeState = const LockState();
    notifyListeners();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildSubject({
    required ThemeData theme,
    required AuthProvider auth,
    required LockProvider lock,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LockProvider>.value(value: lock),
      ],
      child: MaterialApp(
        theme: theme,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: LockScreen(),
        ),
      ),
    );
  }

  testWidgets(
      'LockScreen shows warm Arabic copy in Dark and Light modes and unlocks via LockProvider',
      (tester) async {
    final mockAuth = _MockAuthProvider();
    final mockUser = _MockUser();
    when(() => mockUser.id).thenReturn('user-123');
    when(() => mockAuth.user).thenReturn(mockUser);
    when(() => mockAuth.refreshProfile()).thenAnswer((_) async {});
    when(() => mockAuth.signOut()).thenAnswer((_) async {});

    final fakeLock = _FakeLockProvider(
      const LockState(
        isLocked: true,
        reason: 'missed_prayer',
        prayer: 'fajr',
      ),
    );

    // Verify Dark Mode
    await tester.pumpWidget(
      buildSubject(theme: AppTheme.dark, auth: mockAuth, lock: fakeLock),
    );
    await tester.pumpAndSettle();

    expect(find.text('وقفة استغفار وتجديد نيّة'), findsOneWidget);
    expect(find.textContaining('الفجر'), findsOneWidget);
    expect(find.text('أستغفرُ الله العظيم وأتوبُ إليه'), findsOneWidget);
    expect(find.text('أستغفر الله — متابعة رحلتي'), findsOneWidget);
    // Ensure old harsh wording is removed
    expect(find.textContaining('اعترف بتقصيرك'), findsNothing);
    expect(find.textContaining('النظام الجديد'), findsNothing);

    // Verify Light Mode renders cleanly as well
    await tester.pumpWidget(
      buildSubject(theme: AppTheme.light, auth: mockAuth, lock: fakeLock),
    );
    await tester.pumpAndSettle();
    expect(find.text('وقفة استغفار وتجديد نيّة'), findsOneWidget);

    // Tap CTA to unlock and verify backend contract
    await tester.tap(find.text('أستغفر الله — متابعة رحلتي'));
    await tester.pumpAndSettle();

    expect(fakeLock.unlockedUserId, 'user-123');
    expect(fakeLock.isLocked, isFalse);
    verify(() => mockAuth.refreshProfile()).called(1);
  });
}
