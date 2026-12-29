import 'package:flutter/foundation.dart';

import 'daily_lesson.dart';
import 'daily_lesson_service.dart';

class DailyLessonProvider extends ChangeNotifier {
  List<DailyLesson> _lessons = [];
  DailyLesson? _selectedLesson;
  Set<String> _listenedIds = {};
  bool _loading = false;

  /// All org-scoped lessons (newest first).
  List<DailyLesson> get lessons => List.unmodifiable(_lessons);

  /// Today's / most recent lesson.
  DailyLesson? get latestLesson => _lessons.isNotEmpty ? _lessons.first : null;

  /// Backwards-compatible alias for [latestLesson] used by HomePage.
  DailyLesson? get lesson => latestLesson;

  /// Currently active lesson displayed in [DailyLessonPage].
  DailyLesson? get activeLesson => _selectedLesson ?? latestLesson;

  /// Whether [activeLesson] has been marked as listened.
  bool get listened {
    final current = activeLesson;
    return current != null && _listenedIds.contains(current.id);
  }

  bool isListened(String lessonId) => _listenedIds.contains(lessonId);

  bool get loading => _loading;

  Future<void> loadForUser(String userId) async {
    _loading = true;
    notifyListeners();
    try {
      final results = await Future.wait<dynamic>([
        DailyLessonService.orgLessons(limit: 30),
        DailyLessonService.listenedLessonIds(userId)
            .catchError((_) => <String>{}),
      ]);

      _lessons = results[0] as List<DailyLesson>;
      _listenedIds = results[1] as Set<String>;

      if (_selectedLesson != null) {
        final stillExists = _lessons
            .where((l) => l.id == _selectedLesson!.id)
            .firstOrNull;
        _selectedLesson = stillExists ?? latestLesson;
      } else {
        _selectedLesson = latestLesson;
      }
    } catch (e) {
      debugPrint('DailyLessonProvider.loadForUser: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void selectLesson(DailyLesson target) {
    if (_selectedLesson?.id == target.id) return;
    _selectedLesson = target;
    notifyListeners();
  }

  Future<void> markListened(String userId, {String? lessonId}) async {
    final targetId = lessonId ?? activeLesson?.id;
    if (targetId == null) return;
    await DailyLessonService.markListened(
      userId: userId,
      lessonId: targetId,
    );
    _listenedIds = {..._listenedIds, targetId};
    notifyListeners();
  }
}
