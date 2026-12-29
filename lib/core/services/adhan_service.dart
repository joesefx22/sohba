import 'package:adhan/adhan.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/features/prayer/prayer_log.dart';

class AdhanService {
  AdhanService._();

  static double _lat = AppConfig.defaultLatitude;
  static double _lng = AppConfig.defaultLongitude;

  /// Updates calculation coordinates after reading saved or chosen location.
  static void setLocation(double lat, double lng) {
    _lat = lat;
    _lng = lng;
  }

  static Coordinates get _coordinates => Coordinates(_lat, _lng);

  static CalculationParameters get _params {
    final p = CalculationMethod.egyptian.getParameters();
    p.madhab = Madhab.shafi;
    return p;
  }

  static Map<PrayerName, DateTime> timesForDate(DateTime date) {
    final comps = DateComponents(date.year, date.month, date.day);
    final t = PrayerTimes(_coordinates, comps, _params);
    return {
      PrayerName.fajr: t.fajr,
      PrayerName.dhuhr: t.dhuhr,
      PrayerName.asr: t.asr,
      PrayerName.maghrib: t.maghrib,
      PrayerName.isha: t.isha,
    };
  }

  /// Single prayer time on [onDate] (defaults to today).
  static DateTime timeFor(PrayerName prayer, {DateTime? onDate}) =>
      timesForDate(onDate ?? DateTime.now())[prayer]!;

  static String formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
