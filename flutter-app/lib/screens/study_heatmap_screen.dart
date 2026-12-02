import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/study_store.dart';
import '../services/study_time_store.dart';

/// 84-day (12-week) Study Consistency Heatmap + Mock Score Trend Graph (0 Firestore reads).
class StudyHeatmapScreen extends StatefulWidget {
  const StudyHeatmapScreen({super.key});

  @override
  State<StudyHeatmapScreen> createState() => _StudyHeatmapScreenState();
}

class _StudyHeatmapScreenState extends State<StudyHeatmapScreen> {
  Map<String, int> _secs = <String, int>{};
  List<TestRecord> _hist = <TestRecord>[];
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
    final h = await StudyStore.history();
    if (!mounted) return;
    setState(() {
      _secs = m;
      _streak = st.days;
      _hist = h;
    });
  }

  Color _cellColor(int mins) {
    if (mins <= 0) return AppC.card2;
    if (mins < 15) return const Color(0xFFBBF7D0);
    if (mins < 45) return const Color(0xFF4ADE80);
    if (mins < 90) return const Color(0xFF16A34A);
    return const Color(0xFF15803D);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cells = <_HeatCell>[];
    int activeDays = 0;
    int totalMins = 0;
    for (var i = 83; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final k = _dayKey(d);
      final mins = ((_secs[k] ?? 0) / 60.0).round();
      if (mins > 0) activeDays++;
      totalMins += mins;
      cells.add(_HeatCell(k, mins));
    }
    final totalHrs = (totalMins / 60.0).toStringAsFixed(1);
    final pts = _hist
        .where((x) => x.maxMarks > 0)
        .take(12)
        .toList()
        .reversed
        .map((x) => (x.marks / x.maxMarks * 100).clamp(0.0, 100.0))
        .toList();
    final avgPct = pts.isEmpty ? 0 : (pts.reduce((a, b) => a + b) / pts.length).round();

    return Scaffold(
      appBar: AppBar(title: const Text('🟩 Heatmap & Score Trend')),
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
                Text('📅 Last 84 Days Consistency (12 Weeks)', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text('Active: $activeDays/84 days · Study: $totalHrs hrs · 🔥 Streak: $_streak', style: TextStyle(color: AppC.muted, fontSize: 12)),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: cells.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 12,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 4,
                  ),
                  itemBuilder: (context, idx) {
                    final c = cells[idx];
                    return GestureDetector(
                      onTap: () => setState(() => _selectedInfo = '${c.key}: ${c.mins} min'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _cellColor(c.mins),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppC.line.withOpacity(0.5)),
                        ),
                      ),
                    );
                  },
                ),
                if (_selectedInfo != null) ...[
                  const SizedBox(height: 8),
                  Text(_selectedInfo!, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12.5)),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('Less ', style: TextStyle(color: AppC.muted, fontSize: 11)),
                    for (final m in const [0, 10, 30, 60, 120])
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(color: _cellColor(m), borderRadius: BorderRadius.circular(3), border: Border.all(color: AppC.line)),
                      ),
                    Text(' More', style: TextStyle(color: AppC.muted, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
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
                Text('📈 Mock Score Trend (%)', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                if (pts.length < 2)
                  Text('Mock Test ya Daily Quiz dene ke baad yahan aapka score growth graph dikhega.', style: TextStyle(color: AppC.muted, fontSize: 12.5))
                else ...[
                  SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: CustomPaint(painter: _ScoreTrendPainter(pts, AppC.accent, AppC.gold)),
                  ),
                  const SizedBox(height: 6),
                  Text('Last ${pts.length} tests · Average: $avgPct% (gold reference line)', style: TextStyle(color: AppC.muted, fontSize: 12)),
                ],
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

class _ScoreTrendPainter extends CustomPainter {
  final List<double> pts;
  final Color lineColor;
  final Color avgColor;
  _ScoreTrendPainter(this.pts, this.lineColor, this.avgColor);

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    const pad = 16.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final avg = pts.reduce((a, b) => a + b) / pts.length;
    final avgY = pad + h * (1 - avg / 100);
    canvas.drawLine(
      Offset(pad, avgY),
      Offset(size.width - pad, avgY),
      Paint()..color = avgColor.withOpacity(0.75)..strokeWidth = 1.5,
    );
    final path = Path();
    final dotPaint = Paint()..color = lineColor;
    for (var i = 0; i < pts.length; i++) {
      final x = pad + w * i / (pts.length - 1);
      final y = pad + h * (1 - pts[i] / 100);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4, dotPaint);
    }
    canvas.drawPath(
      path,
      Paint()..color = lineColor..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreTrendPainter old) => old.pts != pts || old.lineColor != lineColor;
}
