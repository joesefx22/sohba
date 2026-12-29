import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'package:sohba/core/data/local/local_prayer_store.dart';
import 'package:sohba/features/prayer/prayer_engine.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'adhan_service.dart';

class HomeWidgetService {
  HomeWidgetService._();

  static const _androidProvider = 'SohbaWidgetProvider';
  static const _qualifiedAndroidProvider =
      'com.example.sohba.SohbaWidgetProvider';

  static Future<void> updateFromLocal(DateTime date) async {
    if (kIsWeb) return;

    try {
      final now = DateTime.now();
      final logs = await LocalPrayerStore.instance.forDate(date);
      final logged = {for (final l in logs) l.prayer: l.status};
      final statuses = PrayerEngine.computeStatuses(
        date: date,
        logged: logged,
        now: now,
      );
      final next = PrayerEngine.currentOrNext(
        date: date,
        statuses: statuses,
        now: now,
      );
      final isPendingNow = next.status == PrayerStatus.pending;
      final label = isPendingNow ? 'الصلاة الآن' : 'الصلاة القادمة';
      final diff = next.at.difference(now);
      final remaining = isPendingNow || diff.isNegative
          ? 'وقت الأداء — سجّلها الآن'
          : diff.inHours > 0
              ? 'باقي ${diff.inHours} س ${diff.inMinutes % 60} د'
              : 'باقي ${diff.inMinutes} دقيقة';

      await Future.wait([
        HomeWidget.saveWidgetData('next_prayer_label', label),
        HomeWidget.saveWidgetData('next_prayer_name', next.prayer.arabicName),
        HomeWidget.saveWidgetData(
          'next_prayer_time',
          AdhanService.formatTime(next.at),
        ),
        HomeWidget.saveWidgetData('next_prayer_remaining', remaining),
        for (final p in PrayerName.values)
          HomeWidget.saveWidgetData(
            'dot_${p.name}',
            (statuses[p] ?? PrayerStatus.upcoming).name,
          ),
      ]);
      await HomeWidget.updateWidget(
        androidName: _androidProvider,
        qualifiedAndroidName: _qualifiedAndroidProvider,
      );
    } catch (e) {
      // Home widget is optional — log and move on
      debugPrint('HomeWidgetService.updateFromLocal: $e');
    }
  }
}
