import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'himmah_transaction.dart';
import 'package:sohba/features/auth/auth_provider.dart';
import 'himmah_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class HimmahPage extends StatefulWidget {
  const HimmahPage({super.key});

  @override
  State<HimmahPage> createState() => _HimmahPageState();
}

class _HimmahPageState extends State<HimmahPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<AuthProvider>().user?.id;
      if (uid != null) context.read<HimmahProvider>().loadForUser(uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sohba;
    final p = context.watch<HimmahProvider>();

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('الهمّة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final uid = context.read<AuthProvider>().user?.id;
              if (uid != null) p.loadForUser(uid);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: palette.isDark ? palette.gold : palette.emerald,
        backgroundColor: palette.sheetSurface,
        onRefresh: () async {
          final uid = context.read<AuthProvider>().user?.id;
          if (uid != null) await p.loadForUser(uid);
        },
        child: p.loading && p.transactions.isEmpty
            ? Center(
                child: CircularProgressIndicator(
                  color: palette.isDark ? palette.mint : palette.emerald,
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _balanceCard(context, p),
                  const SizedBox(height: 16),
                  _infoCard(context),
                  const SizedBox(height: 20),
                  _transactionsHeader(context, p),
                  const SizedBox(height: 8),
                  if (p.transactions.isEmpty)
                    _emptyTransactions(context)
                  else
                    ...p.transactions.map((tx) => _txCard(context, tx)),
                  const SizedBox(height: 24),
                ],
              ),
      ),
    );
  }

  Widget _balanceCard(BuildContext context, HimmahProvider p) {
    final palette = context.sohba;

    return SohbaCard.featured(
      accent: palette.gold,
      borderRadius: 24,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.diamond_outlined,
                  color: palette.goldBright,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'رصيد الهمّة',
                style: AppText.body.copyWith(
                  color: palette.textSecondary,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${p.balance}',
                style: AppText.numberLarge.copyWith(
                  fontSize: 56,
                  color: palette.goldBright,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'همّة',
                style: AppText.body.copyWith(
                  color: palette.textSecondary,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'الهمّة تكافئك على المواصلة اليومية والإنجازات الكبيرة.',
            style: AppText.caption.copyWith(
              fontSize: 13,
              height: 1.5,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(BuildContext context) {
    final palette = context.sohba;

    return SohbaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                color: palette.isDark ? palette.mint : palette.emerald,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'كيف تكسب الهمّة؟',
                style: AppText.section.copyWith(
                  fontSize: 16,
                  color: palette.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow(context, 'مواصلة يومية', '1–3 همّة/يوم'),
          _infoRow(context, 'وسام 7 أيام', '3 همّة'),
          _infoRow(context, 'وسام 30 يومًا', '10 همّة'),
          _infoRow(context, 'وسام 100 يوم', '50 همّة'),
        ],
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    final p = context.sohba;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: p.gold,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(fontSize: 13, color: p.textPrimary),
            ),
          ),
          Text(
            value,
            style: AppText.caption.copyWith(
              color: p.goldBright,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _transactionsHeader(BuildContext context, HimmahProvider p) {
    final palette = context.sohba;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Text(
            'سجل المعاملات',
            style: AppText.section.copyWith(color: palette.textPrimary),
          ),
          const Spacer(),
          if (p.transactions.isNotEmpty)
            Text(
              '${p.transactions.length}',
              style: AppText.caption.copyWith(
                fontSize: 13,
                color: palette.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyTransactions(BuildContext context) {
    final p = context.sohba;
    return SohbaCard(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 42,
            color: p.textSecondary.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            'لا توجد معاملات بعد',
            style: AppText.body.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'ابدأ بمواصلة يومية وستكسب أول همّة',
            style: AppText.caption.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _txCard(BuildContext context, HimmahTransaction tx) {
    final p = context.sohba;
    final positive = tx.isCredit;
    final color = positive ? (p.isDark ? p.mint : p.emerald) : p.warning;

    return SohbaCard.accent(
      accent: color,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      borderRadius: 16,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              positive ? Icons.add : Icons.remove,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.reasonAr,
                  style: AppText.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _relativeTime(tx.createdAt),
                  style: AppText.caption.copyWith(
                    fontSize: 11,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : ''}${tx.amount}',
            style: AppText.numberSmall.copyWith(
              fontSize: 18,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _relativeTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
    return DateFormat('yyyy-MM-dd').format(dt);
  }
}
