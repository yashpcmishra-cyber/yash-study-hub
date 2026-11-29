import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/study_store.dart';
import '../services/study_time_store.dart';

/// Pichle 35 din ka 7-column GitHub-style Study Heatmap (Web YSH PLUS `yHeat`).
/// StudyTimeStore aur StudyStore.readStreak() se data leta hai (0 Firestore reads).
class StudyHeatmapScreen extends StatefulWidget {
  const StudyHeatmapScreen({super.key});

  @override
  State<StudyHeatmapScreen> createState() => _StudyHeatmapScreenState();
}

class _StudyHeatmapScreenState extends State<StudyHeatmapScreen> {
  Map<String, int> _secs = <String, int>{};
  int _streak = 0;
  String? _selectedInfo;

  @override
  void initState() {
    super.initState();
    StudyTimeStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    StudyTimeStore.changes.removeListener(_load);
    super.dispose();
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    final m = await StudyTimeStore.allDaySeconds();
    final st = await StudyStore.readStreak();
    if (!mounted) return;
    setState(() {
      _secs = m;
      _streak = st.days;
    });
  }

  Color _cellColor(int mins) {
    if (mins <= 0) return AppC.card2;
    if (mins < 15) return const Color(0xFFC6E48B);
    if (mins < 45) return const Color(0xFF7BC96F);
    if (mins < 90) return const Color(0xFF239A3B);
    return const Color(0xFF196127);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cells = <_HeatCell>[];
    int activeDays = 0;
    int totalMins = 0;

    for (var i = 34; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final k = _dayKey(d);
      final mins = ((_secs[k] ?? 0) / 60.0).round();
      if (mins > 0) activeDays++;
      totalMins += mins;
      cells.add(_HeatCell(k, mins));
    }
    final totalHrs = (totalMins / 60.0).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(title: const Text('Study Heatmap / हीटमैप')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: cells.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemBuilder: (context, idx) {
                    final c = cells[idx];
                    return GestureDetector(
                      onTap: () => setState(() => _selectedInfo = '${c.key}: ${c.mins} min'),
                      child: Tooltip(
                        message: '${c.key}: ${c.mins} min',
                        child: Container(
                          decoration: BoxDecoration(
                            color: _cellColor(c.mins),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppC.line.withOpacity(0.5)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                if (_selectedInfo != null) ...[
                  Text(
                    _selectedInfo!,
                    style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  'Pichle 35 din · active days: $activeDays · total: $totalHrs hrs · 🔥 streak: $_streak\nगहरा रंग = ज़्यादा पढ़ाई',
                  style: TextStyle(color: AppC.muted, fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Less ', style: TextStyle(color: AppC.muted, fontSize: 11)),
                    for (final m in const [0, 10, 30, 60, 120])
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: _cellColor(m),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    Text(' More', style: TextStyle(color: AppC.muted, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeatCell {
  final String key;
  final int mins;
  const _HeatCell(this.key, this.mins);
}
