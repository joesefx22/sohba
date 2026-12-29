import 'package:flutter/material.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

/// Prayer status lifecycle including `mosque` (50 hasanat) and `qada` (repented makeup).
enum PrayerStatus {
  upcoming,
  pending,
  mosque,
  congregation,
  individual,
  qada,
  missed,
}

enum PrayerName { fajr, dhuhr, asr, maghrib, isha }

extension PrayerNameX on PrayerName {
  String get arabicName {
    switch (this) {
      case PrayerName.fajr:
        return 'الفجر';
      case PrayerName.dhuhr:
        return 'الظهر';
      case PrayerName.asr:
        return 'العصر';
      case PrayerName.maghrib:
        return 'المغرب';
      case PrayerName.isha:
        return 'العشاء';
    }
  }

  String get englishKey => name;

  IconData get icon {
    switch (this) {
      case PrayerName.fajr:
        return Icons.wb_twilight;
      case PrayerName.dhuhr:
        return Icons.wb_sunny;
      case PrayerName.asr:
        return Icons.wb_sunny_outlined;
      case PrayerName.maghrib:
        return Icons.nights_stay;
      case PrayerName.isha:
        return Icons.nightlight;
    }
  }

  /// لون الصلاة في الوردة (متكيف مع الثيم)
  Color themedColor(SohbaPalette p) {
    switch (this) {
      case PrayerName.fajr:
        return p.prayerFajr;
      case PrayerName.dhuhr:
        return p.prayerDhuhr;
      case PrayerName.asr:
        return p.prayerAsr;
      case PrayerName.maghrib:
        return p.prayerMaghrib;
      case PrayerName.isha:
        return p.prayerIsha;
    }
  }

  /// لون الصلاة في الوردة
  Color get flowerColor => themedColor(SohbaPalette.dark);
}

extension PrayerStatusX on PrayerStatus {
  String get arabicLabel {
    switch (this) {
      case PrayerStatus.upcoming:
        return 'لم يأذّن بعد';
      case PrayerStatus.pending:
        return 'لم تُسجَّل بعد';
      case PrayerStatus.mosque:
        return 'مسجد';
      case PrayerStatus.congregation:
        return 'جماعة';
      case PrayerStatus.individual:
        return 'منفردًا';
      case PrayerStatus.qada:
        return 'قضاء';
      case PrayerStatus.missed:
        return 'فائتة';
    }
  }

  Color themedColor(SohbaPalette p) {
    switch (this) {
      case PrayerStatus.upcoming:
        return p.upcoming;
      case PrayerStatus.pending:
        return p.pending;
      case PrayerStatus.mosque:
        return p.mosque;
      case PrayerStatus.congregation:
        return p.congregation;
      case PrayerStatus.individual:
        return p.individual;
      case PrayerStatus.qada:
        return p.qada;
      case PrayerStatus.missed:
        return p.missed;
    }
  }

  Color get color => themedColor(SohbaPalette.dark);

  int get hasanat {
    switch (this) {
      case PrayerStatus.mosque:
        return 50;
      case PrayerStatus.congregation:
        return 27;
      case PrayerStatus.individual:
        return 1;
      case PrayerStatus.qada:
        return 0;
      case PrayerStatus.missed:
        return 0;
      case PrayerStatus.upcoming:
      case PrayerStatus.pending:
        return 0;
    }
  }

  /// On-time recorded prayer (excludes `qada` and `missed`).
  bool get isRecorded =>
      this == PrayerStatus.mosque ||
      this == PrayerStatus.congregation ||
      this == PrayerStatus.individual;

  bool get isQada => this == PrayerStatus.qada;

  bool get isRecordable => this == PrayerStatus.pending;
}

class PrayerLog {
  final String id;
  final String userId;
  final DateTime date;
  final PrayerName prayer;
  final PrayerStatus status;
  final int hasanat;
  final int sayyiat;
  final DateTime? recordedAt;

  const PrayerLog({
    required this.id,
    required this.userId,
    required this.date,
    required this.prayer,
    this.status = PrayerStatus.pending,
    this.hasanat = 0,
    this.sayyiat = 0,
    this.recordedAt,
  });

  bool get isRecorded => status.isRecorded;
  bool get isQada => status == PrayerStatus.qada;
  bool get isMissed => status == PrayerStatus.missed;

  static String makeId(String userId, DateTime date, PrayerName prayer) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${userId}_$y$m${d}_${prayer.name}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'date': _dateOnly(date),
        'prayer': prayer.name,
        'status': status.name,
        'hasanat': hasanat,
        'sayyiat': sayyiat,
        'recorded_at': recordedAt?.toIso8601String(),
      };

  factory PrayerLog.fromJson(Map<String, dynamic> j) {
    final rawStatus = j['status'] as String? ?? 'pending';
    final parsedStatus = PrayerStatus.values.firstWhere(
      (s) => s.name == rawStatus,
      orElse: () => PrayerStatus.pending,
    );
    return PrayerLog(
      id: j['id'] as String,
      userId: j['user_id'] as String,
      date: DateTime.parse(j['date'] as String),
      prayer: PrayerName.values.byName(j['prayer'] as String),
      status: parsedStatus,
      hasanat: (j['hasanat'] as num?)?.toInt() ?? 0,
      sayyiat: (j['sayyiat'] as num?)?.toInt() ?? 0,
      recordedAt: j['recorded_at'] != null
          ? DateTime.parse(j['recorded_at'] as String)
          : null,
    );
  }

  PrayerLog copyWith({
    String? id,
    String? userId,
    DateTime? date,
    PrayerName? prayer,
    PrayerStatus? status,
    int? hasanat,
    int? sayyiat,
    DateTime? recordedAt,
  }) =>
      PrayerLog(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        date: date ?? this.date,
        prayer: prayer ?? this.prayer,
        status: status ?? this.status,
        hasanat: hasanat ?? this.hasanat,
        sayyiat: sayyiat ?? this.sayyiat,
        recordedAt: recordedAt ?? this.recordedAt,
      );

  static String _dateOnly(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final d2 = d.day.toString().padLeft(2, '0');
    return '$y-$m-$d2';
  }
}
