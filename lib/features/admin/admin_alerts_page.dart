import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';
import 'package:sohba/features/auth/auth_provider.dart';

import 'admin_alert.dart';
import 'admin_repository.dart';

class AdminAlertsPage extends StatefulWidget {
  final String? groupId;
  final String? organizationId;

  const AdminAlertsPage({
    super.key,
    this.groupId,
    this.organizationId,
  });

  @override
  State<AdminAlertsPage> createState() => _AdminAlertsPageState();
}

class _AdminAlertsPageState extends State<AdminAlertsPage> {
  late final AdminRepository _repo;
  List<AdminAlert> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = AdminRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _alerts = await _repo.getUnresolvedAlerts(
        groupId: widget.groupId,
        organizationId: widget.organizationId,
      );
    } catch (e) {
      debugPrint('AdminAlerts.load: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolve(AdminAlert a) async {
    final resolvedBy = context.read<AuthProvider>().user?.id;
    try {
      await _repo.resolveAlert(a.id, resolvedBy: resolvedBy);
      await _load();
    } catch (e) {
      debugPrint('AdminAlerts.resolve: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.sohba;

    return GlassScaffold(
      appBar: AppBar(
        title: const Text('يحتاج متابعة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: p.isDark ? p.mint : p.emerald,
              ),
            )
          : _alerts.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'لا توجد حالات تحتاج متابعة',
                      style: AppText.caption.copyWith(color: p.textSecondary),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _alerts.length,
                  itemBuilder: (_, i) {
                    final a = _alerts[i];
                    final color = a.severity == 'high'
                        ? p.error
                        : a.severity == 'normal'
                            ? p.warning
                            : (p.isDark ? p.mint : p.emerald);

                    return SohbaCard.accent(
                      accent: color,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      borderRadius: 16,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.warning_amber_rounded,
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
                                  a.title,
                                  style: AppText.body.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  a.message,
                                  style: AppText.caption.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => _resolve(a),
                            child: const Text('تمت'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
