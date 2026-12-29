import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/features/prayer/prayer_provider.dart';
import 'lock_provider.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _confirmedQada = false;
  bool _unlocking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final lock = context.read<LockProvider>();
      final userId = auth.user?.id;
      if (userId != null &&
          lock.isLocked &&
          lock.missedPrayers.isEmpty &&
          !lock.loadingMissed) {
        lock.loadMissedPrayers(userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final lock = context.watch<LockProvider>();
    final auth = context.watch<AuthProvider>();

    final missedList = lock.missedPrayers;
    final totalPenalty = lock.totalSayyiatPenalty;
    final fallbackPrayer = _resolvePrayerName(lock.state.prayer);
    final accentColor = p.missed;

    return GlassScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SohbaEntrance(
            key: const ValueKey('lock_screen_card'),
            index: 0,
            child: SohbaCard.featured(
              accent: accentColor,
              showRibbon: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(
                        alpha: p.isDark ? 0.16 : 0.11,
                      ),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.mosque_rounded,
                      color: accentColor,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'وقفة قضاء وتوبة',
                    textAlign: TextAlign.center,
                    style: AppText.heading.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'تم إيقاف التطبيق مؤقتًا بسبب فوات صلاة مكتوبة. '
                    'صلِّ ما فاتك قضاءً وأكّد توبتك لمحو السيئات والعودة إلى رحلتك.',
                    style: AppText.body.copyWith(
                      color: p.textSecondary,
                      fontSize: 13.5,
                      height: 1.55,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),

                  // Missed prayer(s) & 200 sayyiat penalty breakdown
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: p.missed.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: p.missed,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                missedList.length > 1
                                    ? 'الصلوات الفائتة (${missedList.length})'
                                    : 'الصلاة الفائتة',
                                style: AppText.subtitle.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.missed.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '+$totalPenalty سيئة',
                                style: AppText.label.copyWith(
                                  color: p.missed,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (lock.loadingMissed && missedList.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.isDark ? p.gold : p.emerald,
                                ),
                              ),
                            ),
                          )
                        else if (missedList.isNotEmpty)
                          ...missedList.map(
                            (log) => _missedPrayerRow(
                              context: context,
                              prayer: log.prayer,
                              date: log.date,
                              sayyiat: log.sayyiat > 0
                                  ? log.sayyiat
                                  : AppConfig.sayyiatPerMissedPrayer,
                            ),
                          )
                        else
                          _missedPrayerRow(
                            context: context,
                            prayer: fallbackPrayer,
                            date: lock.state.lockedDate,
                            sayyiat: AppConfig.sayyiatPerMissedPrayer,
                          ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: p.qada.withValues(
                              alpha: p.isDark ? 0.14 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: p.qada.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 15,
                                color: p.qada,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'تُمحى جميع هذه السيئات وتتحول الصلاة إلى «قضاء» فور التأكيد.',
                                  style: AppText.caption.copyWith(
                                    color: p.textPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Interactive Qada & Tawbah confirmation checkbox
                  InkWell(
                    onTap: _unlocking
                        ? null
                        : () => setState(
                              () => _confirmedQada = !_confirmedQada,
                            ),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: AppMotion.fast,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _confirmedQada
                            ? p.emerald.withValues(
                                alpha: p.isDark ? 0.15 : 0.08,
                              )
                            : p.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _confirmedQada
                              ? p.emerald.withValues(alpha: 0.65)
                              : p.border,
                          width: _confirmedQada ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Checkbox(
                            value: _confirmedQada,
                            onChanged: _unlocking
                                ? null
                                : (v) => setState(
                                      () => _confirmedQada = v == true,
                                    ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'أُقرّ أنني صليت ما فاتني قضاءً، وأستغفر الله وأتوب إليه',
                              style: AppText.body.copyWith(
                                color: p.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Single primary CTA (disabled until checkbox confirmed)
                  AppButton.primary(
                    label: 'تأكيد القضاء والتوبة وفتح التطبيق',
                    icon: Icons.verified_rounded,
                    isLoading: _unlocking,
                    onPressed: (_confirmedQada && !_unlocking)
                        ? _completeQadaAndUnlock
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _unlocking ? null : () => auth.signOut(),
                    child: Text(
                      'تسجيل الخروج',
                      style: AppText.caption.copyWith(
                        color: p.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _missedPrayerRow({
    required BuildContext context,
    required PrayerName? prayer,
    required DateTime? date,
    required int sayyiat,
  }) {
    final p = context.sohba;
    final title = prayer != null ? 'صلاة ${prayer.arabicName}' : 'صلاة فائتة';
    final dateLabel = date != null ? _formatArabicDate(date) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.missed.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              prayer?.icon ?? Icons.access_time_rounded,
              color: p.missed,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.body.copyWith(
                    color: p.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (dateLabel != null)
                  Text(
                    dateLabel,
                    style: AppText.caption.copyWith(
                      color: p.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '+$sayyiat سيئة',
            style: AppText.caption.copyWith(
              color: p.missed,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  PrayerProvider? _maybePrayerProvider(BuildContext context) {
    try {
      return context.read<PrayerProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _completeQadaAndUnlock() async {
    if (_unlocking || !_confirmedQada) return;
    final auth = context.read<AuthProvider>();
    final lock = context.read<LockProvider>();
    final prayerProvider = _maybePrayerProvider(context);

    final userId = auth.user?.id;
    if (userId == null) return;

    setState(() => _unlocking = true);
    try {
      await lock.completeQadaAndUnlock(userId);
      await auth.refreshProfile();
      if (prayerProvider != null) {
        await prayerProvider.load();
      }
    } catch (e) {
      debugPrint('LockScreen._completeQadaAndUnlock: $e');
      if (mounted) {
        final p = context.sohba;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: p.sheetSurface,
            content: Text(
              'تعذّر تأكيد القضاء الآن — تحقق من الاتصال وحاول مجددًا',
              style: AppText.caption.copyWith(color: p.textPrimary),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _unlocking = false);
      }
    }
  }

  static PrayerName? _resolvePrayerName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in PrayerName.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  static String _formatArabicDate(DateTime d) {
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
