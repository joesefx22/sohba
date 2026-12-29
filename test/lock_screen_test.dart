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
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';

class _MockAuthProvider extends Mock implements AuthProvider {}

class _MockPrayerProvider extends Mock implements PrayerProvider {}

class _MockUser extends Mock implements User {}

class _FakeLockProvider extends LockProvider {
  _FakeLockProvider(
    this._fakeState, {
    List<PrayerLog> initialMissed = const [],
  }) : _fakeMissed = initialMissed;

  LockState _fakeState;
  List<PrayerLog> _fakeMissed;
  String? completedUserId;
  int completeCallCount = 0;

  @override
  LockState get state => _fakeState;

  @override
  bool get isLocked => _fakeState.isLocked;

  @override
  List<PrayerLog> get missedPrayers => List.unmodifiable(_fakeMissed);

  @override
  int get totalSayyiatPenalty => _fakeMissed.isNotEmpty
      ? _fakeMissed.fold<int>(0, (s, l) => s + l.sayyiat)
      : (_fakeState.isLocked ? 200 : 0);

  @override
  Future<void> loadMissedPrayers(String userId) async {}

  @override
  Future<Map<String, dynamic>> completeQadaAndUnlock(
    String userId, {
    List<String>? prayerLogIds,
  }) async {
    completedUserId = userId;
    completeCallCount++;
    final count = _fakeMissed.isNotEmpty ? _fakeMissed.length : 1;
    _fakeState = const LockState();
    _fakeMissed = const [];
    notifyListeners();
    return {
      'unlocked': true,
      'qada_count': count,
      'sayyiat_cleared': count * 200,
    };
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
    required PrayerProvider prayer,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<LockProvider>.value(value: lock),
        ChangeNotifierProvider<PrayerProvider>.value(value: prayer),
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
      'LockScreen shows missed prayers & penalty, requires confirmation checkbox, and unlocks via Qada RPC',
      (tester) async {
    final mockAuth = _MockAuthProvider();
    final mockPrayer = _MockPrayerProvider();
    final mockUser = _MockUser();
    when(() => mockUser.id).thenReturn('user-123');
    when(() => mockAuth.user).thenReturn(mockUser);
    when(() => mockAuth.refreshProfile()).thenAnswer((_) async {});
    when(() => mockAuth.signOut()).thenAnswer((_) async {});
    when(() => mockPrayer.load()).thenAnswer((_) async {});

    final fakeLock = _FakeLockProvider(
      LockState(
        isLocked: true,
        reason: 'missed_prayer',
        prayer: 'fajr',
        lockedDate: DateTime(2026, 6, 15),
      ),
      initialMissed: [
        PrayerLog(
          id: 'user-123_20260615_fajr',
          userId: 'user-123',
          date: DateTime(2026, 6, 15),
          prayer: PrayerName.fajr,
          status: PrayerStatus.missed,
          sayyiat: 200,
        ),
        PrayerLog(
          id: 'user-123_20260614_isha',
          userId: 'user-123',
          date: DateTime(2026, 6, 14),
          prayer: PrayerName.isha,
          status: PrayerStatus.missed,
          sayyiat: 200,
        ),
      ],
    );

    // Verify Dark Mode
    await tester.pumpWidget(
      buildSubject(
        theme: AppTheme.dark,
        auth: mockAuth,
        lock: fakeLock,
        prayer: mockPrayer,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('وقفة قضاء وتوبة'), findsOneWidget);
    expect(find.text('صلاة الفجر'), findsOneWidget);
    expect(find.text('صلاة العشاء'), findsOneWidget);
    expect(find.text('+400 سيئة'), findsOneWidget);
    expect(find.text('+200 سيئة'), findsNWidgets(2));
    expect(
      find.text('أُقرّ أنني صليت ما فاتني قضاءً، وأستغفر الله وأتوب إليه'),
      findsOneWidget,
    );
    expect(find.text('تأكيد القضاء والتوبة وفتح التطبيق'), findsOneWidget);

    // Button stays disabled before checkbox is confirmed
    await tester.tap(find.text('تأكيد القضاء والتوبة وفتح التطبيق'));
    await tester.pumpAndSettle();
    expect(fakeLock.completeCallCount, 0);
    expect(fakeLock.isLocked, isTrue);

    // Verify Light Mode renders cleanly as well
    await tester.pumpWidget(
      buildSubject(
        theme: AppTheme.light,
        auth: mockAuth,
        lock: fakeLock,
        prayer: mockPrayer,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('وقفة قضاء وتوبة'), findsOneWidget);

    // Confirm Qada & Tawbah checkbox, then tap unlock button
    await tester.tap(
      find.text('أُقرّ أنني صليت ما فاتني قضاءً، وأستغفر الله وأتوب إليه'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('تأكيد القضاء والتوبة وفتح التطبيق'));
    await tester.pumpAndSettle();

    expect(fakeLock.completeCallCount, 1);
    expect(fakeLock.completedUserId, 'user-123');
    expect(fakeLock.isLocked, isFalse);
    verify(() => mockAuth.refreshProfile()).called(1);
    verify(() => mockPrayer.load()).called(1);
  });
}
