import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'ledger_entry.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'ledger_provider.dart';
import 'package:sohba/core/theme/app_motion.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/animated_number.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class LedgerPage extends StatefulWidget {
  const LedgerPage({super.key});

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<AuthProvider>().user?.id;
      if (uid != null) context.read<LedgerProvider>().loadForUser(uid);
    });
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >
        _scrollCtrl.position.maxScrollExtent - 400) {
      final uid = context.read<AuthProvider>().user?.id;
      if (uid != null) context.read<LedgerProvider>().loadMore(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<LedgerProvider>();

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('سجل رصيدي'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: AnimatedSwitcher(
        duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.normal,
        switchInCurve: AppMotion.curve,
        switchOutCurve: AppMotion.curve,
        child: p.loading
            ? Center(
                key: const ValueKey('ledger_loading'),
                child: CircularProgressIndicator(
                  color: palette.isDark ? palette.goldBright : palette.emerald,
                ),
              )
            : ListView(
                key: const ValueKey('ledger_content'),
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (p.summary != null) _summaryCard(context, p.summary!),
                  const SizedBox(height: 20),
                  if (p.entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Text(
                          'لا توجد معاملات بعد',
                          style: AppText.body.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Icon(
                          Icons.receipt_long,
                          color: palette.goldBright,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'آخر المعاملات',
                          style: AppText.section.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...p.entries.map((e) => _entryCard(context, e)),
                    if (p.loadingMore)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.isDark
                                  ? palette.goldBright
                                  : palette.emerald,
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _summaryCard(BuildContext context, Map<String, dynamic> s) {
    final p = context.sohba;
    final hasanat = (s['total_hasanat'] as num?)?.toInt() ?? 0;
    final sayyiat = (s['total_sayyiat'] as num?)?.toInt() ?? 0;
    final goodColor = p.isDark ? p.mint : p.emerald;

    return SohbaCard.featured(
      accent: p.gold,
      borderRadius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.eco_rounded, color: goodColor, size: 20),
              const SizedBox(width: 8),
              Text(
                'مجموع الحسنات',
                style: AppText.caption.copyWith(
                  fontSize: 12,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedNumber(
            value: hasanat,
            decimals: 0,
            style: AppText.numberLarge.copyWith(
              color: goodColor,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.remove_circle_outline, color: p.error, size: 18),
              const SizedBox(width: 6),
              AnimatedNumber(
                value: sayyiat,
                decimals: 0,
                suffix: ' سيئة',
                style: AppText.body.copyWith(
                  color: p.error,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entryCard(BuildContext context, LedgerEntry e) {
    final p = context.sohba;
    final c = e.isCredit ? (p.isDark ? p.mint : p.emerald) : p.error;

    return SohbaCard.accent(
      accent: c,
      borderRadius: 18,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.withValues(alpha: 0.32)),
            ),
            child: Icon(
              e.isCredit ? Icons.add : Icons.remove,
              color: c,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.description,
                  style: AppText.body.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      e.sourceLabelAr,
                      style: AppText.caption.copyWith(
                        fontSize: 11,
                        color: p.textSecondary,
                      ),
                    ),
                    if (e.note != null) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '• ${e.note!}',
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            fontSize: 11,
                            color: p.isDark ? p.mint : p.emerald,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  DateFormat('yyyy-MM-dd HH:mm').format(e.eventAt),
                  style: AppText.label.copyWith(
                    fontSize: 10,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${e.isCredit ? '+' : ''}${e.amount}',
            style: AppText.numberSmall.copyWith(
              fontSize: 16,
              color: c,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
