import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/features/achievements/achievements_tab.dart';
import 'package:sohba/features/home/home_page.dart';
import 'package:sohba/features/lock/lock_provider.dart';
import 'package:sohba/features/lock/lock_screen.dart';
import 'package:sohba/features/profile/profile_page.dart';
import 'package:sohba/features/sohba/sohba_tab.dart';

import 'worship_tab.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _tab = 0;

  final _worshipKey = GlobalKey<WorshipTabState>();
  final _sohbaKey = GlobalKey<SohbaTabState>();
  final _achievementsKey = GlobalKey<AchievementsTabState>();

  static const _tabs = [
    _TabSpec(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'الرئيسية',
    ),
    _TabSpec(
      icon: Icons.mosque_outlined,
      activeIcon: Icons.mosque_rounded,
      label: 'العبادات',
    ),
    _TabSpec(
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups_rounded,
      label: 'الصحبة',
    ),
    _TabSpec(
      icon: Icons.emoji_events_outlined,
      activeIcon: Icons.emoji_events_rounded,
      label: 'إنجازاتي',
    ),
    _TabSpec(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'حسابي',
    ),
  ];

  void _switchTab(int tabIndex, {int? subTab}) {
    final target = tabIndex.clamp(0, _tabs.length - 1);
    if (_tab != target) {
      HapticFeedback.selectionClick();
      setState(() => _tab = target);
    }
    if (subTab != null) {
      void applySubTab() {
        switch (target) {
          case 1:
            _worshipKey.currentState?.selectTab(subTab);
          case 2:
            _sohbaKey.currentState?.selectTab(subTab);
          case 3:
            _achievementsKey.currentState?.selectTab(subTab);
        }
      }

      if (target == 1 && _worshipKey.currentState != null ||
          target == 2 && _sohbaKey.currentState != null ||
          target == 3 && _achievementsKey.currentState != null) {
        applySubTab();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => applySubTab());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<LockProvider>();
    final reduced = AppMotion.reduced(context);

    final pages = <Widget>[
      HomePage(onSwitchTab: _switchTab),
      WorshipTab(key: _worshipKey),
      SohbaTab(key: _sohbaKey, embedded: true),
      AchievementsTab(key: _achievementsKey, embedded: true),
      const ProfilePage(embedded: true),
    ];

    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : AppMotion.normal,
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve,
      child: lock.isLocked
          ? const LockScreen(key: ValueKey('main_shell_locked'))
          : GlassScaffold(
              key: const ValueKey('main_shell_active'),
              body: Stack(
                fit: StackFit.expand,
                children: List.generate(pages.length, (i) {
                  final active = _tab == i;
                  return KeyedSubtree(
                    key: ValueKey('shell_tab_$i'),
                    child: IgnorePointer(
                      ignoring: !active,
                      child: ExcludeSemantics(
                        excluding: !active,
                        child: AnimatedOpacity(
                          opacity: active ? 1.0 : 0.0,
                          duration: reduced ? Duration.zero : AppMotion.fast,
                          curve: AppMotion.curve,
                          child: TickerMode(
                            enabled: active,
                            child: pages[i],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              bottomNavigationBar: _buildNav(context),
            ),
    );
  }

  Widget _buildNav(BuildContext context) {
    final p = context.sohba;
    final isDark = p.isDark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? p.background.withValues(alpha: 0.96) : p.surface,
        border: Border(
          top: BorderSide(
            color: isDark ? p.gold.withValues(alpha: 0.20) : p.border,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: p.cardShadow,
            blurRadius: isDark ? 22 : 16,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_tabs.length, (i) => _navItem(context, i)),
          ),
        ),
      ),
    );
  }

  Widget _navItem(BuildContext context, int index) {
    final p = context.sohba;
    final isDark = p.isDark;
    final tab = _tabs[index];
    final selected = _tab == index;
    final activeAccent = isDark ? p.gold : p.emerald;
    final activeForeground = isDark ? p.goldBright : p.emerald;
    final color = selected ? activeForeground : p.textSecondary;

    final reduced = AppMotion.reduced(context);

    return Expanded(
      child: GestureDetector(
        onTap: () => _switchTab(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : AppMotion.normal,
          curve: AppMotion.curve,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? [
                            activeAccent.withValues(alpha: 0.22),
                            activeAccent.withValues(alpha: 0.045),
                          ]
                        : [
                            activeAccent.withValues(alpha: 0.14),
                            activeAccent.withValues(alpha: 0.05),
                          ],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? activeAccent.withValues(alpha: isDark ? 0.68 : 0.32)
                  : Colors.transparent,
            ),
            boxShadow: selected && isDark
                ? [
                    BoxShadow(
                      color: activeAccent.withValues(alpha: 0.18),
                      blurRadius: 16,
                    ),
                  ]
                : const [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected && !reduced ? 1.08 : 1.0,
                duration: reduced ? Duration.zero : AppMotion.fast,
                curve: AppMotion.emphasizedCurve,
                child: AnimatedSwitcher(
                  duration: reduced ? Duration.zero : AppMotion.fast,
                  child: Icon(
                    selected ? tab.activeIcon : tab.icon,
                    key: ValueKey('$index-$selected'),
                    size: 24,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}
