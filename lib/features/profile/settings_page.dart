import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/config/app_config.dart';
import 'package:sohba/features/prayer/prayer_log.dart';
import 'package:sohba/core/theme/theme_provider.dart';
import 'package:sohba/core/services/adhan_scheduler.dart';
import 'package:sohba/core/services/adhan_service.dart';
import 'package:sohba/core/services/location_service.dart';
import 'package:sohba/core/services/notification_scheduler.dart';
import 'package:sohba/core/services/notification_service.dart';
import 'package:sohba/features/prayer/prayer_engine.dart';
import 'package:sohba/core/services/push_notification_service.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'package:sohba/features/sohba/group_provider.dart';
import 'package:sohba/features/sohba/join_group_page.dart';
import 'package:sohba/features/sohba/leaderboard_provider.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _notifEnabled = true;
  bool _adhanEnabled = true;
  bool _streakReminder = true;
  int _reminderMinutes = 5;
  String _city = 'القاهرة';
  String _appVersion = AppConfig.appVersion;
  bool _systemPermission = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      NotificationService.isEnabled(),
      NotificationService.isAdhanEnabled(),
      NotificationService.isStreakReminderEnabled(),
      NotificationService.reminderMinutes(),
      LocationService.current(),
      PushNotificationService.hasPermission(),
      _loadAppVersion(),
    ]);

    if (!mounted) return;
    setState(() {
      _notifEnabled = results[0] as bool;
      _adhanEnabled = results[1] as bool;
      _streakReminder = results[2] as bool;
      _reminderMinutes = results[3] as int;
      _city = (results[4] as ({double lat, double lng, String city})).city;
      _systemPermission = results[5] as bool;
      _appVersion = results[6] as String;
      _loading = false;
    });
  }

  Future<String> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        return info.buildNumber.isNotEmpty
            ? '${info.version}+${info.buildNumber}'
            : info.version;
      }
    } catch (e) {
      debugPrint('SettingsPage._loadAppVersion: $e');
    }
    return AppConfig.appVersion;
  }

  Future<void> _requestPermission() async {
    final granted = await PushNotificationService.requestPermissions();
    if (!mounted) return;
    setState(() => _systemPermission = granted);
    if (granted) {
      AppSnackbar.success(context, 'تم تفعيل الإشعارات');
      await _reschedule();
    } else {
      AppSnackbar.error(
        context,
        'لم تُفعَّل الإشعارات — افتح إعدادات النظام',
      );
    }
  }

  Future<void> _reschedule() async {
    try {
      await Future.wait([
        NotificationScheduler.rescheduleAll(),
        AdhanScheduler.reschedule(),
      ]);
    } catch (e) {
      debugPrint('reschedule error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;
    final mintAccent = p.isDark ? p.mint : p.emerald;
    final group = context.watch<GroupProvider>();
    final groupName = (group.group?['name'] as String?)?.trim() ?? '';
    final orgName = group.org.name.trim();
    final groupSubtitle = groupName.isEmpty
        ? 'الانضمام بكود جديد'
        : (orgName.isNotEmpty ? '$groupName • $orgName' : groupName);

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: p.isDark ? p.goldBright : p.emerald,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _section(context, 'المظهر'),
                _appearanceSelector(context),
                if (group.hasGroup) ...[
                  const SizedBox(height: 16),
                  _section(context, 'الصحبة'),
                  _tile(
                    context,
                    icon: Icons.swap_horiz_rounded,
                    title: 'تغيير ${group.org.groupSingular}',
                    subtitle: groupSubtitle,
                    onTap: _confirmLeaveGroup,
                    accent: p.warning,
                  ),
                ],
                const SizedBox(height: 16),
                _section(context, 'الموقع'),
                _tile(
                  context,
                  icon: Icons.location_on,
                  title: 'المدينة',
                  subtitle: _city,
                  onTap: _pickCity,
                  accent: p.iman,
                ),
                const SizedBox(height: 16),
                _section(context, 'توقيتات اليوم'),
                _timesCard(context),
                const SizedBox(height: 16),
                _section(context, 'الإشعارات'),
                if (!_systemPermission) ...[
                  _permissionBanner(context),
                  const SizedBox(height: 10),
                ],
                _switch(
                  context,
                  'تفعيل الإشعارات',
                  'استقبل تنبيهات الصلاة والمواصلة',
                  _notifEnabled,
                  (v) async {
                    setState(() => _notifEnabled = v);
                    await NotificationService.setEnabled(v);
                    await _reschedule();
                  },
                ),
                _switch(
                  context,
                  'الأذان',
                  'إشعار بصوت مرتفع عند دخول الوقت',
                  _adhanEnabled,
                  (v) async {
                    setState(() => _adhanEnabled = v);
                    await NotificationService.setAdhanEnabled(v);
                    await _reschedule();
                  },
                ),
                _switch(
                  context,
                  'تذكير المواصلة',
                  'تنبيه 9 مساءً قبل منتصف الليل',
                  _streakReminder,
                  (v) async {
                    setState(() => _streakReminder = v);
                    await NotificationService.setStreakReminderEnabled(v);
                    await _reschedule();
                  },
                ),
                _tile(
                  context,
                  icon: Icons.timer_outlined,
                  title: 'تذكير قبل الأذان',
                  subtitle: _reminderMinutes == 0
                      ? 'معطّل'
                      : '$_reminderMinutes دقيقة',
                  onTap: _pickReminderMinutes,
                  accent: mintAccent,
                ),
                const SizedBox(height: 12),
                _testButton(context),
                const SizedBox(height: 16),
                _section(context, 'عن التطبيق'),
                _tile(
                  context,
                  icon: Icons.info_outline,
                  title: 'الإصدار',
                  subtitle: _appVersion,
                  onTap: null,
                  accent: p.textSecondary,
                ),
                _tile(
                  context,
                  icon: Icons.mosque,
                  title: 'طريقة الحساب',
                  subtitle: 'الهيئة المصرية العامة للمساحة — شافعي',
                  onTap: null,
                  accent: p.gold,
                ),
              ],
            ),
    );
  }

  Widget _appearanceSelector(BuildContext context) {
    final p = context.sohba;
    final themeProvider = context.watch<ThemeProvider>();
    final current = themeProvider.themeMode;

    const options = [
      (
        mode: ThemeMode.dark,
        label: 'الوضع الليلي',
        subtitle: 'زمردي عميق مع لمسات ذهبية دافئة',
        icon: Icons.dark_mode_rounded,
      ),
      (
        mode: ThemeMode.light,
        label: 'الوضع النهاري',
        subtitle: 'عاجي هادئ مع أخضر زمردي ملكي',
        icon: Icons.light_mode_rounded,
      ),
      (
        mode: ThemeMode.system,
        label: 'تلقائي (حسب الجهاز)',
        subtitle: 'يتبع إعدادات مظهر النظام تلقائيًا',
        icon: Icons.brightness_auto_rounded,
      ),
    ];

    return SohbaCard.featured(
      accent: p.gold,
      showRibbon: false,
      borderRadius: 20,
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          for (int i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _appearanceOption(
              context: context,
              label: options[i].label,
              subtitle: options[i].subtitle,
              icon: options[i].icon,
              selected: current == options[i].mode,
              onTap: () => themeProvider.setThemeMode(options[i].mode),
            ),
          ],
        ],
      ),
    );
  }

  Widget _appearanceOption({
    required BuildContext context,
    required String label,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.sohba;
    final accent = p.isDark ? p.gold : p.emerald;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: p.isDark ? 0.16 : 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: p.isDark ? 0.65 : 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected
                      ? accent.withValues(alpha: 0.20)
                      : p.surfaceElevated,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: selected
                        ? accent.withValues(alpha: 0.45)
                        : p.border,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? (p.isDark ? p.goldBright : p.emerald)
                      : p.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppText.body.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? (p.isDark ? p.goldBright : p.emerald)
                            : p.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppText.caption.copyWith(
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: selected
                    ? (p.isDark ? p.goldBright : p.emerald)
                    : p.textSecondary.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) {
    final p = context.sohba;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 4, top: 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              gradient: p.isDark ? p.goldGradient : p.primaryGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: AppText.caption.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: p.isDark ? p.goldBright : p.emerald,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionBanner(BuildContext context) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: p.warning,
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: p.warning, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'الإشعارات غير مسموح بها في النظام',
                  style: AppText.body.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'افتح الإعدادات واسمح بالإشعارات حتى تصلك تنبيهات الصلاة.',
            style: AppText.caption.copyWith(
              fontSize: 12,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: _requestPermission,
              icon: const Icon(Icons.notifications_active, size: 18),
              label: const Text('سماح'),
              style: FilledButton.styleFrom(
                backgroundColor: p.warning,
                foregroundColor: p.textOnAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _testButton(BuildContext context) {
    final p = context.sohba;
    final mintAccent = p.isDark ? p.mint : p.emerald;

    return SohbaCard.accent(
      accent: mintAccent,
      borderRadius: 18,
      padding: EdgeInsets.zero,
      onTap: () async {
        await NotificationScheduler.sendTest();
        if (!context.mounted) return;
        AppSnackbar.info(context, 'أُرسل — سيصل خلال 5 ثوانٍ');
      },
      child: ListTile(
        leading: Icon(Icons.notification_add, color: mintAccent),
        title: Text(
          'إشعار تجريبي',
          style: AppText.body.copyWith(
            color: p.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'سيصل خلال 5 ثوانٍ',
          style: AppText.caption.copyWith(color: p.textSecondary),
        ),
        trailing: Icon(Icons.chevron_left, color: p.textSecondary),
      ),
    );
  }

  Widget _switch(
    BuildContext context,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChange,
  ) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: value ? p.emerald : p.border,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: SwitchListTile(
        title: Text(
          title,
          style: AppText.body.copyWith(
            color: p.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppText.caption.copyWith(
            fontSize: 11,
            color: p.textSecondary,
          ),
        ),
        value: value,
        onChanged: onChange,
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    required Color accent,
  }) {
    final p = context.sohba;
    return SohbaCard.accent(
      accent: accent,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: accent, size: 19),
        ),
        title: Text(
          title,
          style: AppText.body.copyWith(
            color: p.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppText.caption.copyWith(
            fontSize: 11,
            color: p.textSecondary,
          ),
        ),
        trailing: onTap != null
            ? Icon(Icons.chevron_left, size: 18, color: p.textSecondary)
            : null,
      ),
    );
  }

  Widget _timesCard(BuildContext context) {
    final p = context.sohba;
    final timelines = PrayerEngine.computeAllTimelines();
    return SohbaCard.featured(
      accent: p.gold,
      showRibbon: false,
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: timelines.entries.map((e) {
          final accent = e.key.themedColor(p);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(e.key.icon, size: 16, color: accent),
                ),
                const SizedBox(width: 10),
                Text(
                  e.key.arabicName,
                  style: AppText.body.copyWith(
                    color: p.textPrimary,
                    fontSize: 13.5,
                  ),
                ),
                const Spacer(),
                Text(
                  AdhanService.formatTime(e.value.adhan),
                  style: AppText.caption.copyWith(
                    color: p.goldBright,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _pickCity() async {
    final selected = await showModalBottomSheet<(String, double, double)>(
      context: context,
      builder: (ctx) {
        final p = ctx.sohba;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: LocationService.presetCities.map((c) {
            return ListTile(
              title: Text(
                c.$1,
                style: AppText.body.copyWith(color: p.textPrimary),
              ),
              onTap: () => Navigator.pop(ctx, c),
              selected: c.$1 == _city,
              selectedTileColor: p.gold.withValues(alpha: 0.15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            );
          }).toList(),
        );
      },
    );

    if (selected != null) {
      await LocationService.set(
        lat: selected.$2,
        lng: selected.$3,
        city: selected.$1,
      );
      AdhanService.setLocation(selected.$2, selected.$3);
      await _reschedule();
      if (mounted) {
        setState(() => _city = selected.$1);
        AppSnackbar.success(context, 'تم تحديث الموقع');
      }
    }
  }

  Future<void> _pickReminderMinutes() async {
    final options = [0, 5, 10, 15, 30];
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) {
        final p = ctx.sohba;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: options.map((m) {
            final label = m == 0 ? 'معطّل' : '$m دقيقة';
            return ListTile(
              title: Text(
                label,
                style: AppText.body.copyWith(color: p.textPrimary),
              ),
              selected: m == _reminderMinutes,
              selectedTileColor: p.gold.withValues(alpha: 0.15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap: () => Navigator.pop(ctx, m),
            );
          }).toList(),
        );
      },
    );

    if (choice != null) {
      await NotificationService.setReminderMinutes(choice);
      await _reschedule();
      if (mounted) setState(() => _reminderMinutes = choice);
    }
  }

  Future<void> _confirmLeaveGroup() async {
    final p = context.sohba;
    final auth = context.read<AuthProvider>();
    final group = context.read<GroupProvider>();
    final leaderboard = context.read<LeaderboardProvider>();
    final userId = auth.user?.id;
    if (userId == null) return;

    final singular = group.org.groupSingular;
    final currentName = (group.group?['name'] as String?)?.trim() ?? singular;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تغيير $singular؟'),
        content: Text(
          'ستغادر «$currentName» وتنتقل لإدخال كود جديد. ستبقى صلواتك وحسناتك ومواصلتك محفوظة بالكامل.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'مغادرة وتغيير',
              style: TextStyle(color: p.warning, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    await group.leaveGroup(userId);
    leaderboard.clear();
    await auth.refreshProfile();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const JoinGroupPage()),
      (_) => false,
    );
  }
}
