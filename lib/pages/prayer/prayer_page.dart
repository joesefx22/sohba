import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/prayer_log.dart';
import '../../providers/auth_provider.dart';
import '../../providers/habit_streak_provider.dart';
import '../../providers/prayer_provider.dart';
import '../../providers/streak_provider.dart';
import '../../services/adhan_service.dart';
import '../../services/prayer_engine.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text.dart';
import '../../widgets/prayer_flower.dart';

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PrayerProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final prayer = context.watch<PrayerProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F3),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF146C43),
          onRefresh: () => prayer.load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              _buildHeader(prayer),
              const SizedBox(height: 16),
              _buildWeekStrip(prayer),
              const SizedBox(height: 16),
              _buildFlowerAndTotal(prayer),
              const SizedBox(height: 20),
              _buildPrayerCards(prayer),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // Header — أخضر مع اسم اليوم والمجموع
  // ═══════════════════════════════════════════════════════════
  Widget _buildHeader(PrayerProvider prayer) {
    final date = prayer.selectedDate;
    final dayName = _arabicDay(date.weekday);
    final dateStr = '${date.day} ${_arabicMonth(date.month)} ${date.year}';
    final total = prayer.todayHasanat;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF146C43), Color(0xFF1E9B6B)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.mosque_rounded,
                  color: Colors.white, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'صلاة $dayName',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      dateStr,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.stars_rounded,
                        color: Color(0xFFFFE082), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$total / 250',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // شريط أيام الأسبوع
  // ═══════════════════════════════════════════════════════════
  Widget _buildWeekStrip(PrayerProvider prayer) {
    final today = DateTime.now();
    final startOfWeek = today.subtract(Duration(days: today.weekday % 7));
    final days = List.generate(7, (i) {
      final d = startOfWeek.add(Duration(days: i));
      return d;
    });

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE6)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: days.map((d) {
          final isToday = _isSameDay(d, today);
          final isSelected = _isSameDay(d, prayer.selectedDate);
          return Column(
            children: [
              Text(
                _arabicShortDay(d.weekday),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight:
                      isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? const Color(0xFF146C43)
                      : const Color(0xFF8A9790),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? const Color(0xFF146C43)
                      : isToday
                          ? const Color(0xFFEEF6F1)
                          : Colors.transparent,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${d.day}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isSelected
                        ? Colors.white
                        : const Color(0xFF183A2C),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // الوردة + النقاط
  // ═══════════════════════════════════════════════════════════
  Widget _buildFlowerAndTotal(PrayerProvider prayer) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6EBE6)),
      ),
      child: Row(
        children: [
          PrayerFlowerWidget(statuses: prayer.statuses, size: 110),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مجموع حسنات اليوم',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6B7C73),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${prayer.todayHasanat}',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF146C43),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      '/ 250',
                      style: TextStyle(
                        fontSize: 16,
                        color: Color(0xFF8A9790),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _motivational(prayer.todayHasanat),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7C73),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _motivational(int total) {
    if (total >= 250) return 'ما شاء الله! يوم كامل في المسجد';
    if (total >= 150) return 'ما شاء الله، استمر على الخير';
    if (total >= 50) return 'بداية طيبة، واصل';
    return 'ابدأ الآن — كل صلاة في المسجد بـ 50 حسنة';
  }

  // ═══════════════════════════════════════════════════════════
  // كروت الصلوات
  // ═══════════════════════════════════════════════════════════
  Widget _buildPrayerCards(PrayerProvider prayer) {
    final now = DateTime.now();
    final times = AdhanService.timesForDate(prayer.selectedDate);

    return Column(
      children: [
        for (final p in PrayerName.values)
          _buildPrayerCard(
            prayer: prayer,
            prayerName: p,
            status: prayer.statuses[p] ?? PrayerStatus.pending,
            adhanTime: times[p]!,
            now: now,
          ),
      ],
    );
  }

  Widget _buildPrayerCard({
    required PrayerProvider prayer,
    required PrayerName prayerName,
    required PrayerStatus status,
    required DateTime adhanTime,
    required DateTime now,
  }) {
    final accent = prayerName.flowerColor;
    final canRecord = status.isRecordable;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE6)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: accent, width: 4.5),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    prayerName.arabicName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF183A2C),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AdhanService.formatTime(adhanTime),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8A9790),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: status.color.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status.arabicLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: status.color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (canRecord)
                Row(
                  children: [
                    _optBtn(
                      'مسجد',
                      '+50',
                      status == PrayerStatus.mosque,
                      const Color(0xFF146C43),
                      () => _record(prayer, prayerName, PrayerStatus.mosque),
                    ),
                    const SizedBox(width: 6),
                    _optBtn(
                      'جماعة',
                      '+27',
                      status == PrayerStatus.congregation,
                      const Color(0xFF1E9B87),
                      () => _record(
                          prayer, prayerName, PrayerStatus.congregation),
                    ),
                    const SizedBox(width: 6),
                    _optBtn(
                      'منفردًا',
                      '+1',
                      status == PrayerStatus.individual,
                      const Color(0xFFD9961A),
                      () => _record(
                          prayer, prayerName, PrayerStatus.individual),
                    ),
                    const SizedBox(width: 6),
                    _optBtn(
                      'لم أصلِّ',
                      '0',
                      status == PrayerStatus.missed,
                      const Color(0xFFB5495B),
                      () => _record(prayer, prayerName, PrayerStatus.missed),
                    ),
                  ],
                )
              else if (status.isRecorded)
                Row(
                  children: [
                    _optBtn(
                      'مسجد',
                      '+50',
                      status == PrayerStatus.mosque,
                      const Color(0xFF146C43),
                      () => _record(prayer, prayerName, PrayerStatus.mosque),
                    ),
                    const SizedBox(width: 6),
                    _optBtn(
                      'جماعة',
                      '+27',
                      status == PrayerStatus.congregation,
                      const Color(0xFF1E9B87),
                      () => _record(
                          prayer, prayerName, PrayerStatus.congregation),
                    ),
                    const SizedBox(width: 6),
                    _optBtn(
                      'منفردًا',
                      '+1',
                      status == PrayerStatus.individual,
                      const Color(0xFFD9961A),
                      () => _record(
                          prayer, prayerName, PrayerStatus.individual),
                    ),
                  ],
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        status == PrayerStatus.missed
                            ? Icons.warning_amber_rounded
                            : Icons.schedule,
                        size: 18,
                        color: status.color,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        status == PrayerStatus.missed
                            ? 'فاتت — 200 سيئة'
                            : 'لم يأذّن بعد',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: status.color,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _optBtn(
    String label,
    String pts,
    bool active,
    Color color,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? color : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? color : color.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : const Color(0xFF2B3A33),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                pts,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? Colors.white.withValues(alpha: .9)
                      : const Color(0xFF6B7C73),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _record(
    PrayerProvider prayer,
    PrayerName p,
    PrayerStatus status,
  ) async {
    final ok = await prayer.recordWithStatus(p, status);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتهى وقت هذه الصلاة')),
      );
      return;
    }
    try {
      final auth = context.read<AuthProvider>();
      final userId = auth.user?.id;
      if (userId != null) {
        await Future.wait([
          auth.refreshProfile(),
          context.read<StreakProvider>().recordActivity(userId: userId),
          context.read<HabitStreakProvider>().loadForUser(userId),
        ]);
      }
    } catch (_) {}
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _arabicDay(int weekday) {
    const names = [
      'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس',
      'الجمعة', 'السبت', 'الأحد',
    ];
    return names[weekday - 1];
  }

  String _arabicShortDay(int weekday) {
    const names = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    return names[weekday - 1];
  }

  String _arabicMonth(int m) {
    const names = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    return names[m - 1];
  }
}