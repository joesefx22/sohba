import 'package:sohba/features/prayer/prayer_log.dart';

/// Daily qiyam, duha, and sunnah tracking row from `public.qiyam_logs`
/// (migrations 007, 019, 021).
class QiyamLog {
  final String userId;
  final DateTime date;
  final bool prayedWitr;
  final bool prayedShaf;
  final bool prayedDuha;
  final int sunnahRakat;
  final int tahajjudRakat;
  final int duaCount;
  final int fajrSunnah;
  final int dhuhrSunnah;
  final int asrSunnah;
  final int maghribSunnah;
  final int ishaSunnah;
  final bool qiyamPrayed;
  final bool duaDone;
  final DateTime? updatedAt;

  const QiyamLog({
    required this.userId,
    required this.date,
    this.prayedWitr = false,
    this.prayedShaf = false,
    this.prayedDuha = false,
    this.sunnahRakat = 0,
    this.tahajjudRakat = 0,
    this.duaCount = 0,
    this.fajrSunnah = 0,
    this.dhuhrSunnah = 0,
    this.asrSunnah = 0,
    this.maghribSunnah = 0,
    this.ishaSunnah = 0,
    this.qiyamPrayed = false,
    this.duaDone = false,
    this.updatedAt,
  });

  DateTime get dayKey => DateTime(date.year, date.month, date.day);

  bool get shafWitr => prayedShaf && prayedWitr;
  bool get hasDua => duaDone || duaCount > 0;
  bool get hasQiyam => qiyamPrayed || tahajjudRakat > 0;

  Map<PrayerName, int> get sunnahByPrayer => {
        PrayerName.fajr: fajrSunnah,
        PrayerName.dhuhr: dhuhrSunnah,
        PrayerName.asr: asrSunnah,
        PrayerName.maghrib: maghribSunnah,
        PrayerName.isha: ishaSunnah,
      };

  int get totalSunnahRakat {
    final perPrayerSum =
        fajrSunnah + dhuhrSunnah + asrSunnah + maghribSunnah + ishaSunnah;
    return perPrayerSum > sunnahRakat ? perPrayerSum : sunnahRakat;
  }

  factory QiyamLog.fromJson(Map<String, dynamic> json) {
    return QiyamLog(
      userId: json['user_id'] as String? ?? '',
      date: DateTime.parse(json['date'] as String),
      prayedWitr: json['prayed_witr'] == true,
      prayedShaf: json['prayed_shaf'] == true,
      prayedDuha: json['prayed_duha'] == true,
      sunnahRakat: (json['sunnah_rakat'] as num?)?.toInt() ?? 0,
      tahajjudRakat: (json['tahajjud_rakat'] as num?)?.toInt() ?? 0,
      duaCount: (json['dua_count'] as num?)?.toInt() ?? 0,
      fajrSunnah: (json['fajr_sunnah'] as num?)?.toInt() ?? 0,
      dhuhrSunnah: (json['dhuhr_sunnah'] as num?)?.toInt() ?? 0,
      asrSunnah: (json['asr_sunnah'] as num?)?.toInt() ?? 0,
      maghribSunnah: (json['maghrib_sunnah'] as num?)?.toInt() ?? 0,
      ishaSunnah: (json['isha_sunnah'] as num?)?.toInt() ?? 0,
      qiyamPrayed: json['qiyam_prayed'] == true,
      duaDone: json['dua_done'] == true,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
    );
  }

  /// Normalized map representation compatible with [BadgeEngine].
  Map<String, dynamic> toBadgeMap() => {
        'witr': prayedWitr,
        'shaf': prayedShaf,
        'duha': prayedDuha,
        'sunnah_rakat': totalSunnahRakat,
        'tahajjud_rakat': tahajjudRakat,
        'dua_count': duaCount,
        'qiyam_prayed': hasQiyam,
        'dua_done': hasDua,
        'fajr_sunnah': fajrSunnah,
        'dhuhr_sunnah': dhuhrSunnah,
        'asr_sunnah': asrSunnah,
        'maghrib_sunnah': maghribSunnah,
        'isha_sunnah': ishaSunnah,
      };
}
