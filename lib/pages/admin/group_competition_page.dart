import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GroupCompetitionPage extends StatefulWidget {
  const GroupCompetitionPage({super.key});

  @override
  State<GroupCompetitionPage> createState() => _GroupCompetitionPageState();
}

class _GroupCompetitionPageState extends State<GroupCompetitionPage> {
  DateTimeRange _range = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 6)),
    end: DateTime.now(),
  );
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Supabase.instance.client.rpc(
        'get_groups_leaderboard',
        params: {
          'p_start_date': _fmt(_range.start),
          'p_end_date': _fmt(_range.end),
        },
      );
      setState(() {
        _rows = (res as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (e) {
      debugPrint('GroupCompetitionPage._load: $e');
      setState(() {
        _rows = [];
        _loading = false;
      });
    }
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F2),
      appBar: AppBar(
        title: const Text('منصة أوائل الفرق'),
        backgroundColor: const Color(0xFF146C43),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range),
            onPressed: _pickRange,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF146C43)),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                InkWell(
                  onTap: _pickRange,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE3E8E2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'فترة المنافسة: ${_fmt(_range.start)} ← ${_fmt(_range.end)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF183A2C),
                            ),
                          ),
                        ),
                        const Icon(Icons.edit_calendar,
                            color: Color(0xFF146C43), size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_rows.isNotEmpty) _podium(_rows.take(3).toList()),
                const SizedBox(height: 16),
                if (_rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'لا توجد بيانات لهذه الفترة',
                        style: TextStyle(color: Color(0xFF8A9790)),
                      ),
                    ),
                  )
                else
                  ..._rows.map(_rowCard),
              ],
            ),
    );
  }

  Widget _rowCard(Map<String, dynamic> r) {
    final rank = (r['rank'] as num).toInt();
    final isFirst = rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF6F1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: isFirst
                ? const Color(0xFFEAB308)
                : const Color(0xFFB4BCC4),
            child: Text(
              '$rank',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r['group_name']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF183A2C),
                  ),
                ),
                Text(
                  '${r['members_count']} عضو • ${r['mosque_count']} صلاة مسجد',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7C73),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${r['total_points']} حسنة',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF146C43),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _podium(List<Map<String, dynamic>> top) {
    Widget bar(Map<String, dynamic>? r, double h, Color c, String pos) {
      if (r == null) return const Expanded(child: SizedBox());
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: c,
              child: Text(
                pos,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${r['group_name']}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              '${r['total_points']} حسنة',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Container(
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.85),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          bar(top.length > 1 ? top[1] : null, 85, const Color(0xFFA8B3BE), '2'),
          bar(top.isNotEmpty ? top[0] : null, 115, const Color(0xFFEAB308), '1'),
          bar(top.length > 2 ? top[2] : null, 68, const Color(0xFFCD8B52), '3'),
        ],
      ),
    );
  }
}