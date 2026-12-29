import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/profile/himmah_provider.dart';
import 'package:sohba/features/achievements/streak_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';

class StreakProtectionSheet extends StatelessWidget {
  const StreakProtectionSheet({super.key});

  static Future<void> show(BuildContext context) {
    final p = context.sohba;
    return showModalBottomSheet(
      context: context,
      backgroundColor: p.sheetSurface,
      isDismissible: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const StreakProtectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final himmah = context.watch<HimmahProvider>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: p.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Icon(Icons.local_fire_department, size: 56, color: p.streak),
          const SizedBox(height: 12),
          Text(
            'حافظ على سلسلتك',
            style: AppText.heading.copyWith(fontSize: 22, color: p.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'فاتك يوم أمس بدون نشاط. ادفع 1 همّة لحماية سلسلتك والاستمرار.',
            style: AppText.caption.copyWith(height: 1.6, color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'رصيدك: ',
                style: AppText.caption.copyWith(
                  fontSize: 14,
                  color: p.textSecondary,
                ),
              ),
              Text(
                '${himmah.balance} همّة',
                style: AppText.numberSmall.copyWith(
                  fontSize: 18,
                  color: p.goldBright,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          AppButton.gold(
            onPressed: himmah.balance < 1 ? null : () => _protect(context),
            label: 'ادفع 1 همّة',
            icon: Icons.shield,
            expanded: true,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'ليس الآن',
              style: TextStyle(color: p.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _protect(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id;
    if (userId == null) return;
    final streak = context.read<StreakProvider>();
    final himmah = context.read<HimmahProvider>();

    final ok = await streak.protectYesterday(userId);
    if (!context.mounted) return;

    if (ok) {
      await himmah.refreshBalance(userId);
      await auth.refreshProfile();
      if (!context.mounted) return;
      Navigator.pop(context);
      AppSnackbar.success(context, 'تم الحفاظ على سلسلتك');
    } else {
      AppSnackbar.error(context, 'فشل — تأكد من رصيدك');
    }
  }
}
