import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sohba/core/services/update_service.dart';
import 'package:sohba/core/theme/app_theme.dart';

Future<void> showUpdateDialog(
  BuildContext context,
  UpdateInfo info, {
  bool dismissible = true,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: dismissible && !info.force,
    builder: (ctx) {
      final p = ctx.sohba;
      return PopScope(
        canPop: !info.force,
        child: AlertDialog(
          title: Row(
            children: [
              Icon(Icons.system_update, color: p.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  info.force ? 'تحديث مطلوب' : 'تحديث متاح',
                  style: AppText.heading.copyWith(
                    fontSize: 18,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الإصدار الجديد: ${info.version}',
                style: AppText.body.copyWith(
                  color: p.goldBright,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              if (info.releaseNotes.isNotEmpty)
                Text(
                  info.releaseNotes,
                  style: AppText.caption.copyWith(color: p.textSecondary),
                ),
            ],
          ),
          actions: [
            if (!info.force)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('لاحقًا'),
              ),
            ElevatedButton(
              onPressed: () async {
                final uri = Uri.parse(info.downloadUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: p.gold,
                foregroundColor: p.textOnAccent,
              ),
              child: const Text('تحميل الآن'),
            ),
          ],
        ),
      );
    },
  );
}
