import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sohba/core/services/update_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_state.dart';

typedef UpdateUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _defaultLaunchExternal(Uri uri) {
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<void> showUpdateDialog(
  BuildContext context,
  UpdateInfo info, {
  bool dismissible = true,
  UpdateUrlLauncher? urlLauncher,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: dismissible && !info.force,
    builder: (ctx) => UpdateDialog(
      info: info,
      urlLauncher: urlLauncher,
    ),
  );
}

class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.info,
    this.urlLauncher,
  });

  final UpdateInfo info;
  final UpdateUrlLauncher? urlLauncher;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _launching = false;

  Future<void> _download() async {
    if (_launching) return;

    final rawUrl = widget.info.downloadUrl.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !UpdateService.isValidDownloadUrl(rawUrl)) {
      _showLaunchError();
      return;
    }

    setState(() => _launching = true);
    var launched = false;
    try {
      final launcher = widget.urlLauncher ?? _defaultLaunchExternal;
      launched = await launcher(uri);
    } catch (e) {
      debugPrint('UpdateDialog launchUrl error: $e');
      launched = false;
    } finally {
      if (mounted) {
        setState(() => _launching = false);
      }
    }

    if (!launched && mounted) {
      _showLaunchError();
    }
  }

  void _showLaunchError() {
    AppSnackbar.error(
      context,
      'تعذّر فتح رابط التحميل، تحقّق من الاتصال أو المتصفح وحاول مرة أخرى',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final info = widget.info;
    final accent = info.force
        ? p.warning
        : (p.isDark ? p.gold : p.emerald);
    final versionColor = p.isDark ? p.goldBright : p.emerald;
    final notes = info.releaseNotes.trim();

    return PopScope(
      canPop: !info.force,
      child: AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: accent.withValues(alpha: p.isDark ? 0.45 : 0.30),
          ),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: p.isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: p.isDark ? 0.45 : 0.30),
                ),
              ),
              child: Icon(
                info.force
                    ? Icons.system_update_rounded
                    : Icons.new_releases_rounded,
                color: accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                info.force ? 'تحديث مطلوب' : 'تحديث جديد متاح',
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 18,
                    color: versionColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الإصدار الجديد: ${info.version}',
                      style: AppText.body.copyWith(
                        color: versionColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (info.force) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: p.warning.withValues(alpha: p.isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: p.warning.withValues(alpha: 0.40),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: p.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'هذا التحديث ضروري لمواصلة استخدام التطبيق.',
                        style: AppText.caption.copyWith(
                          color: p.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'ما الجديد في هذا الإصدار:',
                style: AppText.caption.copyWith(
                  color: p.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      notes,
                      style: AppText.body.copyWith(
                        color: p.textPrimary,
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!info.force)
            TextButton(
              onPressed: _launching ? null : () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: p.textSecondary,
              ),
              child: const Text('لاحقًا'),
            ),
          ElevatedButton.icon(
            onPressed: _launching ? null : _download,
            icon: _launching
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.textOnAccent,
                    ),
                  )
                : const Icon(Icons.download_rounded, size: 18),
            label: Text(_launching ? 'جارٍ الفتح...' : 'تحميل الآن'),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: p.textOnAccent,
              disabledBackgroundColor: accent.withValues(alpha: 0.6),
              disabledForegroundColor: p.textOnAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }
}
