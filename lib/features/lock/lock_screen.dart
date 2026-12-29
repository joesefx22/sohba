import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'lock_provider.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _unlocking = false;

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final lock = context.watch<LockProvider>();
    final auth = context.watch<AuthProvider>();

    final prayerName = lock.state.prayer ?? '';
    final hasPrayer = prayerName.isNotEmpty;
    final prayerEnum = PrayerName.values.firstWhere(
      (pr) => pr.name == prayerName,
      orElse: () => PrayerName.fajr,
    );
    final accentColor = p.isDark ? p.gold : p.emerald;

    return GlassScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SohbaEntrance(
            key: const ValueKey('lock_screen_card'),
            index: 0,
            child: SohbaCard.featured(
              accent: accentColor,
              showRibbon: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(
                        alpha: p.isDark ? 0.16 : 0.12,
                      ),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.42),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.mosque_rounded,
                      color: p.isDark ? p.goldBright : p.emerald,
                      size: 42,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'وقفة استغفار وتجديد نيّة',
                    textAlign: TextAlign.center,
                    style: AppText.heading.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasPrayer
                        ? 'فاتت صلاة ${prayerEnum.arabicName} — وباب الله مفتوحٌ دائمًا للتائبين'
                        : 'باب الله مفتوحٌ دائمًا — لحظة صدقٍ واستغفار تُجدّد بها مسيرتك',
                    style: AppText.body.copyWith(
                      color: p.textSecondary,
                      fontSize: 14,
                      height: 1.55,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: p.gold.withValues(alpha: p.isDark ? 0.35 : 0.28),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'أستغفرُ الله العظيم وأتوبُ إليه',
                          textAlign: TextAlign.center,
                          style: AppText.subtitle.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: p.goldBright,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'كلّنا نضعف أحيانًا، وخير الخطّائين التوّابون. '
                          'جدّد نيّتك بالاستغفار، وصلّها إن لم تكن قد أدّيتها، '
                          'ثم واصل رحلتك بهمةٍ وطمأنينة.',
                          style: AppText.caption.copyWith(
                            fontSize: 12.5,
                            height: 1.65,
                            color: p.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppButton.primary(
                    label: 'أستغفر الله — متابعة رحلتي',
                    icon: Icons.favorite_rounded,
                    isLoading: _unlocking,
                    onPressed: _unlocking ? null : _unlock,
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

  Future<void> _unlock() async {
    if (_unlocking) return;
    final auth = context.read<AuthProvider>();
    final lock = context.read<LockProvider>();

    final userId = auth.user?.id;
    if (userId == null) return;

    setState(() => _unlocking = true);
    try {
      await lock.unlock(userId);
      await auth.refreshProfile();
    } finally {
      if (mounted) {
        setState(() => _unlocking = false);
      }
    }
  }
}
