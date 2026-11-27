import 'package:home_widget/home_widget.dart';
import 'package:sohba/data/local/local_prayer_store.dart';
import 'package:sohba/models/prayer_log.dart';
import 'package:sohba/services/adhan_service.dart';
import 'package:sohba/services/prayer_engine.dart';

class HomeWidgetService {
  HomeWidgetService._();

  static const _androidProvider = 'SohbaWidgetProvider';

  static Future<void> updateFromLocal(DateTime date) async {
    try {
      final logs = await LocalPrayerStore.instance.forDate(date);
      final statuses = {for (final l in logs) l.prayer: l.status};
      final next = PrayerEngine.currentOrNext(
        date: date,
        statuses: statuses,
        now: DateTime.now(),
      );
      final diff = next.at.difference(DateTime.now());
      final remaining = diff.isNegative
          ? 'الآن'
          : '${diff.inHours} س ${diff.inMinutes % 60} د';

      await Future.wait([
        HomeWidget.saveWidgetData('next_prayer_name', next.prayer.arabicName),
        HomeWidget.saveWidgetData(
            'next_prayer_time', AdhanService.formatTime(next.at)),
        HomeWidget.saveWidgetData('next_prayer_remaining', remaining),
        for (final p in PrayerName.values)
          HomeWidget.saveWidgetData(
            'dot_${p.name}',
            (statuses[p] ?? PrayerStatus.pending).name,
          ),
      ]);
      await HomeWidget.updateWidget(androidName: _androidProvider);
    } catch (e) {
      // Home widget is optional — log and move on
      // ignore: avoid_print
      print('HomeWidgetService.updateFromLocal: $e');
    }
  }
}