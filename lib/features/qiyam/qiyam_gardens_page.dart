import 'package:flutter/material.dart' hide Badge;
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/achievements/badge.dart';
import 'package:sohba/features/achievements/badge_provider.dart';
import 'package:sohba/features/achievements/habit_streak_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/features/achievements/title_provider.dart';
import 'package:sohba/features/achievements/widgets/badge_unlock_animation.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'qiyam_repository.dart';

class QiyamGardensPage extends StatefulWidget {
  final bool embedded;
  const QiyamGardensPage({super.key, this.embedded = false});

  @override
  State<QiyamGardensPage> createState() => _QiyamGardensPageState();
}

class _QiyamGardensPageState extends State<QiyamGardensPage> {
  late final QiyamRepository _repo;
  final Set<String> _celebratedBadgeIds = <String>{};

  bool _loading = true;
  bool _saving = false;

  bool _shafWitr = false;
  bool _duaDone = false;
  bool _qiyamPrayed = false;
  bool _duhaPrayed = false;

  final Map<PrayerName, int> _sunnah = {
    PrayerName.fajr: 0,
    PrayerName.dhuhr: 0,
    PrayerName.asr: 0,
    PrayerName.maghrib: 0,
    PrayerName.isha: 0,
  };

  @override
  void initState() {
    super.initState();
    _repo = QiyamRepository();
    _load();
  }

  Future<void> _load() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    setState(() => _loading = true);
    try {
      final log = await _repo.getForDate(userId: userId);
      if (log != null) {
        _shafWitr = log.shafWitr;
        _duaDone = log.hasDua;
        _qiyamPrayed = log.hasQiyam;
        _duhaPrayed = log.prayedDuha;
        _sunnah
          ..[PrayerName.fajr] = log.fajrSunnah
          ..[PrayerName.dhuhr] = log.dhuhrSunnah
          ..[PrayerName.asr] = log.asrSunnah
          ..[PrayerName.maghrib] = log.maghribSunnah
          ..[PrayerName.isha] = log.ishaSunnah;
      }
    } catch (e) {
      debugPrint('QiyamGardens._load: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveQiyam({
    bool? shafWitr,
    bool? dua,
    bool? qiyam,
  }) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;

    setState(() => _saving = true);
    try {
      final nextShafWitr = shafWitr ?? _shafWitr;
      final nextDua = dua ?? _duaDone;
      final nextQiyam = qiyam ?? _qiyamPrayed;

      await _repo.logGarden(
        userId: userId,
        shafWitr: nextShafWitr,
        duaDone: nextDua,
        qiyamPrayed: nextQiyam,
      );
      if (!mounted) return;
      setState(() {
        _shafWitr = nextShafWitr;
        _duaDone = nextDua;
        _qiyamPrayed = nextQiyam;
      });
      AppSnackbar.success(context, 'تقبّل الله');
      await _syncAfterGardenChange(
        userId: userId,
        evaluateUnlocks: nextShafWitr || nextDua || nextQiyam,
      );
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveDuha(bool value) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;

    setState(() => _saving = true);
    try {
      if (value) {
        await _repo.logDuha(userId: userId);
      } else {
        await _repo.log(userId: userId, duha: false);
      }
      if (!mounted) return;
      setState(() => _duhaPrayed = value);
      if (value) AppSnackbar.success(context, 'تقبّل الله');
      await _syncAfterGardenChange(
        userId: userId,
        evaluateUnlocks: value,
      );
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSunnah(PrayerName prayer, int rakat) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;

    setState(() => _saving = true);
    try {
      await _repo.logSunnah(
        userId: userId,
        prayer: prayer,
        rakat: rakat,
      );
      if (!mounted) return;
      setState(() => _sunnah[prayer] = rakat);
      final h = (rakat ~/ 2) * 20;
      AppSnackbar.success(context, '+$h حسنة');
      await _syncAfterGardenChange(
        userId: userId,
        evaluateUnlocks: rakat > 0,
      );
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _syncAfterGardenChange({
    required String userId,
    required bool evaluateUnlocks,
  }) async {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    final badgeProvider = context.read<BadgeProvider>();
    final titleProvider = context.read<TitleProvider>();
    final streakProvider = context.read<StreakProvider>();
    final habitProvider = context.read<HabitStreakProvider>();

    try {
      await authProvider.refreshProfile();
    } catch (e) {
      debugPrint('QiyamGardens.refreshProfile: $e');
    }

    final totalHasanat =
        ((authProvider.profile?['total_hasanat'] ?? 0) as num).toInt();
    final habitMap = <String, int>{
      for (final h in habitProvider.all) h.habitKey: h.currentStreak,
    };

    try {
      if (!evaluateUnlocks) {
        await badgeProvider.refreshContext(
          userId,
          fallbackOverallStreak: streakProvider.currentStreak,
          fallbackTotalHasanat: totalHasanat,
          fallbackHabitStreaks: habitMap,
        );
        return;
      }

      final List<Badge> newlyUnlocked =
          await badgeProvider.refreshContextAndEvaluate(
        userId,
        titleProvider: titleProvider,
        fallbackOverallStreak: streakProvider.currentStreak,
        fallbackTotalHasanat: totalHasanat,
        fallbackHabitStreaks: habitMap,
      );

      if (newlyUnlocked.isNotEmpty) {
        try {
          await authProvider.refreshProfile();
        } catch (_) {}

        for (final badge in newlyUnlocked) {
          if (!mounted) break;
          if (!_celebratedBadgeIds.add(badge.id)) continue;
          await BadgeUnlockAnimation.show(context: context, badge: badge);
        }
        badgeProvider.clearJustUnlocked();
      }
    } catch (e) {
      debugPrint('QiyamGardens._syncAfterGardenChange: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final content = _loading
        ? Center(
            child: CircularProgressIndicator(
              color: p.isDark ? p.mint : p.emerald,
            ),
          )
        : _buildContent(context);

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: content,
      );
    }
    return GlassScaffold(
      appBar: AppBar(
        title: const Text('جنان القيام والسنن'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: content,
    );
  }

  Widget _buildContent(BuildContext context) {
    final p = context.sohba;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _gardenHeader(
          context,
          Icons.nights_stay_rounded,
          'جنة قيام الليل',
          'من العشاء للفجر',
          p.iman,
        ),
        const SizedBox(height: 12),
        _qiyamGarden(context),
        const SizedBox(height: 20),
        _gardenHeader(
          context,
          Icons.wb_sunny_rounded,
          'جنة صلاة الضحى',
          'من الشروق للظهر',
          p.gold,
        ),
        const SizedBox(height: 12),
        _duhaGarden(context),
        const SizedBox(height: 20),
        _gardenHeader(
          context,
          Icons.mosque_rounded,
          'جنة السنن',
          'لكل فرض سننه',
          p.isDark ? p.mint : p.emerald,
        ),
        const SizedBox(height: 12),
        _sunnahGarden(context),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _gardenHeader(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Color c,
  ) {
    final p = context.sohba;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: c, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppText.section.copyWith(fontSize: 19, color: c),
              ),
              Text(
                subtitle,
                style: AppText.caption.copyWith(color: p.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _qiyamGarden(BuildContext context) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: p.iman,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _questionRow(
            context,
            'هل صليت الشفع والوتر؟',
            '+20 حسنة',
            _shafWitr,
            (v) => _saveQiyam(shafWitr: v),
          ),
          _questionRow(
            context,
            'هل دعوت في القيام؟',
            '+10 حسنة',
            _duaDone,
            (v) => _saveQiyam(dua: v),
          ),
          _questionRow(
            context,
            'هل صليت القيام؟',
            '+20 حسنة',
            _qiyamPrayed,
            (v) => _saveQiyam(qiyam: v),
          ),
        ],
      ),
    );
  }

  Widget _duhaGarden(BuildContext context) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: p.gold,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _questionRow(
            context,
            'هل صليت الضحى النهاردة؟',
            '+20 حسنة',
            _duhaPrayed,
            _saveDuha,
          ),
        ],
      ),
    );
  }

  Widget _sunnahGarden(BuildContext context) {
    final p = context.sohba;
    final activeColor = p.isDark ? p.mint : p.emerald;

    return Column(
      children: PrayerName.values.map((prayerName) {
        final currentRakat = _sunnah[prayerName] ?? 0;
        final hasanat = (currentRakat ~/ 2) * 20;
        return SohbaCard(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    prayerName.icon,
                    color: prayerName.themedColor(p),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'سنن ${prayerName.arabicName}',
                      style: AppText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  if (hasanat > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '+$hasanat',
                        style: AppText.caption.copyWith(
                          color: p.goldBright,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [0, 2, 4, 6].map((r) {
                  final selected = currentRakat == r;
                  final label = r == 0 ? 'لم أصلِّ' : '$r ركعة';
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: GestureDetector(
                        onTap:
                            _saving ? null : () => _saveSunnah(prayerName, r),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? p.emerald.withValues(alpha: p.isDark ? 0.25 : 0.14)
                                : p.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? p.emerald : p.border,
                            ),
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(
                              fontSize: 11,
                              color: selected ? activeColor : p.textSecondary,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _questionRow(
    BuildContext context,
    String question,
    String reward,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    final p = context.sohba;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question,
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w500,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  reward,
                  style: AppText.caption.copyWith(
                    color: p.goldBright,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: _saving ? null : onChanged,
          ),
        ],
      ),
    );
  }
}
