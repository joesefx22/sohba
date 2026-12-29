import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:sohba/core/services/update_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/update_dialog.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('UpdateService version comparison & resolution', () {
    test('parses semver strings with or without leading v', () {
      expect(UpdateService.tryParseVersion('1.0.0')?.toString(), '1.0.0');
      expect(UpdateService.tryParseVersion('v1.2.3')?.toString(), '1.2.3');
      expect(UpdateService.tryParseVersion(' V2.0.1-beta.1 ')?.major, 2);
      expect(UpdateService.tryParseVersion(''), isNull);
      expect(UpdateService.tryParseVersion('not-a-version'), isNull);
    });

    test('compares semver cleanly and uses versionCode as tiebreaker', () {
      expect(
        UpdateService.isNewerVersion(
          currentVersion: '1.0.0',
          currentCode: 10,
          candidateVersion: '1.0.1',
          candidateCode: 11,
        ),
        isTrue,
      );
      expect(
        UpdateService.isNewerVersion(
          currentVersion: '1.0.0',
          currentCode: 10,
          candidateVersion: '1.0.0',
          candidateCode: 10,
        ),
        isFalse,
      );
      expect(
        UpdateService.isNewerVersion(
          currentVersion: '1.0.0',
          currentCode: 10,
          candidateVersion: '1.0.0',
          candidateCode: 11,
        ),
        isTrue,
      );
      expect(
        UpdateService.isNewerVersion(
          currentVersion: '1.2.0',
          currentCode: 10,
          candidateVersion: '1.1.9',
          candidateCode: 20,
        ),
        isFalse,
      );
      // Falls back to versionCode when semver cannot be parsed
      expect(
        UpdateService.isNewerVersion(
          currentVersion: 'dev',
          currentCode: 10,
          candidateVersion: '1.0.1',
          candidateCode: 11,
        ),
        isTrue,
      );
    });

    test('resolves latest release from app_versions rows and propagates force_update', () {
      final rows = <Map<String, dynamic>>[
        {
          'platform': 'android',
          'version': '1.0.2',
          'version_code': 12,
          'download_url':
              'https://github.com/joesefx22/sohba/releases/download/v1.0.2/sohba-v1.0.2.apk',
          'release_notes': 'تحسينات الأداء',
          'force_update': false,
        },
        {
          'platform': 'android',
          'version': '1.0.1',
          'version_code': 11,
          'download_url':
              'https://github.com/joesefx22/sohba/releases/download/v1.0.1/sohba-v1.0.1.apk',
          'release_notes': 'تحديث أمني مهم',
          'force_update': true,
        },
        {
          'platform': 'android',
          'version': '1.0.0',
          'version_code': 10,
          'download_url':
              'https://github.com/joesefx22/sohba/releases/download/v1.0.0/sohba-v1.0.0.apk',
          'release_notes': 'الإصدار الأول',
          'force_update': false,
        },
      ];

      // User on 1.0.0+10 skipped forced 1.0.1 -> gets 1.0.2 with force = true
      final updateFor100 = UpdateService.resolveUpdate(
        rows: rows,
        currentVersion: '1.0.0',
        currentCode: 10,
      );
      expect(updateFor100, isNotNull);
      expect(updateFor100!.version, '1.0.2');
      expect(updateFor100.versionCode, 12);
      expect(updateFor100.releaseNotes, 'تحسينات الأداء');
      expect(updateFor100.force, isTrue);

      // User on 1.0.1+11 only needs optional 1.0.2 -> force = false
      final updateFor101 = UpdateService.resolveUpdate(
        rows: rows,
        currentVersion: '1.0.1',
        currentCode: 11,
      );
      expect(updateFor101, isNotNull);
      expect(updateFor101!.version, '1.0.2');
      expect(updateFor101.force, isFalse);

      // User on latest 1.0.2+12 -> null
      final updateFor102 = UpdateService.resolveUpdate(
        rows: rows,
        currentVersion: '1.0.2',
        currentCode: 12,
      );
      expect(updateFor102, isNull);
    });

    test('ignores rows with invalid or missing download_url', () {
      final update = UpdateService.resolveUpdate(
        rows: [
          {
            'version': '2.0.0',
            'version_code': 20,
            'download_url': 'not-a-valid-url',
            'release_notes': 'bad',
            'force_update': true,
          },
          {
            'version': '1.5.0',
            'version_code': 15,
            'download_url': '',
            'release_notes': 'empty',
            'force_update': false,
          },
        ],
        currentVersion: '1.0.0',
        currentCode: 10,
      );
      expect(update, isNull);
    });
  });

  group('UpdateDialog widget', () {
    const optionalUpdate = UpdateInfo(
      version: '1.0.1',
      versionCode: 11,
      downloadUrl:
          'https://github.com/joesefx22/sohba/releases/download/v1.0.1/sohba-v1.0.1.apk',
      releaseNotes: '• تحسين سرعة التطبيق\n• إصلاح إشعارات الأذان',
      force: false,
    );

    const forcedUpdate = UpdateInfo(
      version: '1.1.0',
      versionCode: 15,
      downloadUrl:
          'https://github.com/joesefx22/sohba/releases/download/v1.1.0/sohba-v1.1.0.apk',
      releaseNotes: 'تحديث إلزامي لمزامنة البيانات',
      force: true,
    );

    Widget buildHost({
      required ThemeData theme,
      required UpdateInfo info,
      UpdateUrlLauncher? launcher,
    }) {
      return MaterialApp(
        theme: theme,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(
                    ctx,
                    info,
                    urlLauncher: launcher,
                  ),
                  child: const Text('فتح'),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets(
      'renders optional update in Dark Mode, launches APK URL, and can be dismissed',
      (tester) async {
        Uri? launchedUri;
        await tester.pumpWidget(
          buildHost(
            theme: AppTheme.dark,
            info: optionalUpdate,
            launcher: (uri) async {
              launchedUri = uri;
              return true;
            },
          ),
        );

        await tester.tap(find.text('فتح'));
        await tester.pumpAndSettle();

        expect(find.text('تحديث جديد متاح'), findsOneWidget);
        expect(find.text('الإصدار الجديد: 1.0.1'), findsOneWidget);
        expect(
          find.text('• تحسين سرعة التطبيق\n• إصلاح إشعارات الأذان'),
          findsOneWidget,
        );
        expect(find.text('لاحقًا'), findsOneWidget);

        await tester.tap(find.text('تحميل الآن'));
        await tester.pumpAndSettle();
        expect(launchedUri.toString(), optionalUpdate.downloadUrl);

        await tester.tap(find.text('لاحقًا'));
        await tester.pumpAndSettle();
        expect(find.byType(UpdateDialog), findsNothing);
      },
    );

    testWidgets(
      'renders forced update in Light Mode without dismiss button and shows error snackbar if launch fails',
      (tester) async {
        await tester.pumpWidget(
          buildHost(
            theme: AppTheme.light,
            info: forcedUpdate,
            launcher: (_) async => false,
          ),
        );

        await tester.tap(find.text('فتح'));
        await tester.pumpAndSettle();

        expect(find.text('تحديث مطلوب'), findsOneWidget);
        expect(find.text('الإصدار الجديد: 1.1.0'), findsOneWidget);
        expect(find.text('تحديث إلزامي لمزامنة البيانات'), findsOneWidget);
        expect(find.text('لاحقًا'), findsNothing);

        // Barrier tap should NOT dismiss a forced update
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.byType(UpdateDialog), findsOneWidget);

        // Failed launch shows Arabic error snackbar
        await tester.tap(find.text('تحميل الآن'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'تعذّر فتح رابط التحميل، تحقّق من الاتصال أو المتصفح وحاول مرة أخرى',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
