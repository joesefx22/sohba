import 'package:flutter_test/flutter_test.dart';

import 'package:sohba/features/lessons/youtube_utils.dart';
import 'package:sohba/features/sohba/organization_info.dart';

void main() {
  group('extractYouTubeId', () {
    test('extracts ID from standard youtube.com/watch?v= URLs', () {
      expect(
        extractYouTubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId(
          'https://youtube.com/watch?list=PL123&v=abc_DEF-012&t=45s',
        ),
        'abc_DEF-012',
      );
      expect(
        extractYouTubeId('https://m.youtube.com/watch?v=dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId('https://music.youtube.com/watch?v=dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId('www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
    });

    test('extracts ID from youtu.be short links', () {
      expect(
        extractYouTubeId('https://youtu.be/dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId('http://youtu.be/abc_DEF-012?si=xyz987&t=12'),
        'abc_DEF-012',
      );
      expect(
        extractYouTubeId('youtu.be/dQw4w9WgXcQ/'),
        'dQw4w9WgXcQ',
      );
    });

    test('extracts ID from youtube.com/shorts/ and /embed/ links', () {
      expect(
        extractYouTubeId('https://www.youtube.com/shorts/dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId(
          'https://youtube.com/shorts/abc_DEF-012?feature=share',
        ),
        'abc_DEF-012',
      );
      expect(
        extractYouTubeId('https://www.youtube.com/embed/dQw4w9WgXcQ?rel=0'),
        'dQw4w9WgXcQ',
      );
      expect(
        extractYouTubeId(
          'https://www.youtube-nocookie.com/embed/abc_DEF-012',
        ),
        'abc_DEF-012',
      );
    });

    test('returns null for non-YouTube, blank, or malformed URLs', () {
      expect(extractYouTubeId(null), isNull);
      expect(extractYouTubeId(''), isNull);
      expect(extractYouTubeId('   '), isNull);
      expect(extractYouTubeId('https://drive.google.com/file/d/12345678901'), isNull);
      expect(extractYouTubeId('https://example.com/watch?v=dQw4w9WgXcQ'), isNull);
      expect(extractYouTubeId('https://notyoutube.com/watch?v=dQw4w9WgXcQ'), isNull);
      expect(extractYouTubeId('https://www.youtube.com/watch?v=short'), isNull);
      expect(extractYouTubeId('https://www.youtube.com/shorts/'), isNull);
      expect(extractYouTubeId('https://youtu.be/'), isNull);
    });

    test('builds expected hqdefault thumbnail URL', () {
      expect(
        youtubeThumbnailUrl('dQw4w9WgXcQ'),
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
    });
  });

  group('OrganizationInfo dynamic Arabic labels', () {
    test('returns school Arabic labels', () {
      const org = OrganizationInfo(
        id: 'org-1',
        name: 'مدرسة النور',
        type: 'school',
      );

      expect(org.isSchool, isTrue);
      expect(org.groupSingular, 'الفصل');
      expect(org.groupPlural, 'الفصول');
      expect(org.myGroupLabel, 'فصلي');
      expect(org.memberLabel, 'طالب');
      expect(org.typeLabel, 'مدرسة');
    });

    test('returns mosque Arabic labels', () {
      const org = OrganizationInfo(
        id: 'org-2',
        name: 'مسجد الهدى',
        type: 'mosque',
      );

      expect(org.isMosque, isTrue);
      expect(org.groupSingular, 'الفرقة');
      expect(org.groupPlural, 'الفرق');
      expect(org.myGroupLabel, 'فرقتي');
      expect(org.memberLabel, 'عضو');
      expect(org.typeLabel, 'مسجد');
    });

    test('returns general Arabic labels and normalizes unknown types', () {
      const general = OrganizationInfo(
        id: 'org-3',
        name: 'مؤسسة صحبة العامة',
        type: 'general',
      );
      const unknown = OrganizationInfo(
        id: 'org-4',
        name: 'جهة أخرى',
        type: 'custom_unknown',
      );

      for (final org in [general, unknown]) {
        expect(org.isGeneral, isTrue);
        expect(org.type, 'general');
        expect(org.groupSingular, 'المجموعة');
        expect(org.groupPlural, 'المجموعات');
        expect(org.myGroupLabel, 'مجموعتي');
        expect(org.memberLabel, 'عضو');
        expect(org.typeLabel, 'عام');
      }
    });

    test('serializes and deserializes JSON cleanly and builds invite message', () {
      final parsed = OrganizationInfo.fromJson({
        'id': 'org-9',
        'name': 'مدرسة الفلاح',
        'type': 'SCHOOL',
      });

      expect(parsed.id, 'org-9');
      expect(parsed.name, 'مدرسة الفلاح');
      expect(parsed.type, 'school');
      expect(parsed.toJson(), {
        'id': 'org-9',
        'name': 'مدرسة الفلاح',
        'type': 'school',
      });

      final invite = parsed.buildInviteMessage(
        groupName: 'أولى إعدادي أ',
        joinCode: 'abc123',
      );
      expect(invite, contains('الفصل «أولى إعدادي أ»'));
      expect(invite, contains('مدرسة الفلاح'));
      expect(invite, contains('ABC123'));
    });
  });
}
