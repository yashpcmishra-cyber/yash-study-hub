import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/auto_time_tracker.dart';
import 'study_timer_screen.dart';

/// Auto Study Time Usage & Activity Breakdown screen (matches Web zAutoTimeView).
/// 100% local SharedPreferences, 0 Firestore calls.
class AutoTimeUsageScreen extends StatefulWidget {
  const AutoTimeUsageScreen({super.key});

  @override
  State<AutoTimeUsageScreen> createState() => _AutoTimeUsageScreenState();
}

class _AutoTimeUsageScreenState extends State<AutoTimeUsageScreen> {
  int _totalSec = 0;
  int _todaySec = 0;
  Map<String, int> _byType = const <String, int>{};

  @override
  void initState() {
    super.initState();
    AutoTimeTracker.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AutoTimeTracker.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final tot = await AutoTimeTracker.totalUsageSeconds();
    final td = await AutoTimeTracker.todayUsageSeconds();
    final by = await AutoTimeTracker.usageByType();
    if (!mounted) return;
    setState(() {
      _totalSec = tot;
      _todaySec = td;
      _byType = by;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('⏱️ Auto Study Time Usage')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              children: [
                Text(
                  'Total Time Usage (Auto-Tracked)',
                  style: TextStyle(color: AppC.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                Text(
                  AutoTimeTracker.fmtUsage(_totalSec),
                  style: TextStyle(color: AppC.accent, fontSize: 34, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  'Today: ${AutoTimeTracker.fmtUsage(_todaySec)} · Manual timer ki zaroorat nahi — PDF, Mocks, Videos aur Study ka samay apne aap save hota hai.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.muted, fontSize: 12.5, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('📊 Activity Breakdown', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 12),
                _row('📄 PDFs Reading', _byType['pdf'] ?? 0),
                _row('📝 Mocks & Quizzes', _byType['mocks'] ?? 0),
                _row('🎬 Videos', _byType['videos'] ?? 0),
                _row('📚 Other Study', _byType['study'] ?? 0),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StudyTimerScreen()),
            ),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Open Manual Pomodoro Timer / मैनुअल टाइमर'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, int sec) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: AppC.text, fontSize: 14)),
          Text(
            AutoTimeTracker.fmtUsage(sec),
            style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
