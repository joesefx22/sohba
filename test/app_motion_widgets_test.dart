import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/animated_number.dart';
import 'package:sohba/core/widgets/press_scale.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppMotion tokens', () {
    test('exposes standardized Phase 6 durations and curves', () {
      expect(AppMotion.fast, const Duration(milliseconds: 160));
      expect(AppMotion.normal, const Duration(milliseconds: 260));
      expect(AppMotion.gentle, const Duration(milliseconds: 420));
      expect(AppMotion.curve, Curves.easeOutCubic);
      expect(AppMotion.emphasizedCurve, Curves.easeOutBack);
    });
  });

  group('AnimatedNumber', () {
    testWidgets('animates smoothly to updated value in Dark and Light modes',
        (tester) async {
      var value = 100;
      var theme = AppTheme.dark;

      late StateSetter updateState;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            updateState = setState;
            return MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: AnimatedNumber(
                    value: value,
                    decimals: 0,
                    suffix: ' حسنة',
                  ),
                ),
              ),
            );
          },
        ),
      );

      expect(find.text('100 حسنة'), findsOneWidget);

      // Update value and switch to Light mode
      updateState(() {
        value = 250;
        theme = AppTheme.light;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // Mid-animation value should be between 100 and 250
      expect(find.text('100 حسنة'), findsNothing);

      await tester.pumpAndSettle();
      expect(find.text('250 حسنة'), findsOneWidget);
    });
  });

  group('PressScale', () {
    testWidgets('fires onTap when enabled and ignores taps when null',
        (tester) async {
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Column(
              children: [
                PressScale(
                  onTap: () => taps++,
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('enabled'),
                  ),
                ),
                const PressScale(
                  onTap: null,
                  child: SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('disabled'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('enabled'));
      await tester.pumpAndSettle();
      expect(taps, 1);

      await tester.tap(find.text('disabled'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });
  });

  group('SohbaEntrance', () {
    testWidgets('plays once on mount and does not re-trigger on parent rebuild',
        (tester) async {
      var counter = 0;
      late StateSetter updateState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            updateState = setState;
            return MaterialApp(
              theme: AppTheme.dark,
              home: Scaffold(
                body: SohbaEntrance(
                  key: const ValueKey('section_once'),
                  index: 1,
                  child: Text('count:$counter'),
                ),
              ),
            );
          },
        ),
      );

      // Mid-entrance should be animating via Opacity.
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(Opacity), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('count:0'), findsOneWidget);
      // Once completed, SohbaEntrance returns child directly without Opacity wrapper.
      expect(find.byType(Opacity), findsNothing);

      updateState(() => counter = 1);
      await tester.pump();
      expect(find.text('count:1'), findsOneWidget);
      // Must NOT re-wrap in Opacity or flicker back to 0 on rebuild.
      expect(find.byType(Opacity), findsNothing);
    });
  });
}
