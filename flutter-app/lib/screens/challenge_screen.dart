import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/aspirant_store.dart';
import '../services/study_store.dart';

/// 7-Day Personal Challenge & Trophy Room (+50 XP on completion).
/// 100% local SharedPreferences, 0 Firestore calls. Matches Web #/challenge.
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key});

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  ActiveChallenge? _active;
  List<TrophyRecord> _trophies = const <TrophyRecord>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    AspirantStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AspirantStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final c = await AspirantStore.getChallenge();
    final t = await AspirantStore.getTrophies();
    if (!mounted) return;
    setState(() {
      _active = c;
      _trophies = t;
      _loading = false;
    });
  }

  Future<void> _start(ChallengePreset preset) async {
    await AspirantStore.startChallenge(preset);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🏆 7-Day Challenge started!')),
    );
  }

  Future<void> _checkIn() async {
    final unlocked = await AspirantStore.checkInToday();
    if (!mounted) return;
    if (unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🏆 Challenge Completed! Trophy Unlocked (+50 XP)'),
          duration: Duration(seconds: 3),
        ),
      );
    } else {
      final c = await AspirantStore.getChallenge();
      if (!mounted) return;
      final n = c?.completedCount ?? 0;
      final t = c?.target ?? 7;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ Day $n/$t checked in!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final td = StudyStore.today();
    return Scaffold(
      appBar: AppBar(title: const Text('🏆 7-Day Personal Challenge')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_active != null) _activeCard(_active!, td) else _pickerCard(),
                if (_trophies.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppC.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppC.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🏆 Unlocked Trophies (${_trophies.length})',
                          style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        for (final tr in _trophies)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Text('🏆', style: TextStyle(fontSize: 16)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    tr.title,
                                    style: TextStyle(color: AppC.text, fontWeight: FontWeight.w600, fontSize: 13.5),
                                  ),
                                ),
                                Text(tr.won, style: TextStyle(color: AppC.muted, fontSize: 11.5)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _activeCard(ActiveChallenge c, String todayKey) {
    final n = c.completedCount;
    final pct = ((n * 100) / c.target).round().clamp(0, 100);
    final doneToday = c.isDoneOn(todayKey);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🔥 Active: ${c.title}', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15.5)),
          const SizedBox(height: 4),
          Text('${c.sub} · Progress: $n/${c.target} ($pct%)', style: TextStyle(color: AppC.muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (n / c.target).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppC.card2,
              valueColor: AlwaysStoppedAnimation<Color>(c.isCompleted ? AppC.green : AppC.accent),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: List<Widget>.generate(c.target, (i) {
              final ok = i < n;
              return Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ok ? AppC.green : AppC.card2,
                ),
                child: Text(
                  ok ? '✓' : '${i + 1}',
                  style: TextStyle(
                    color: ok ? Colors.white : AppC.text70,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (c.isCompleted)
                Expanded(
                  child: Text(
                    '🏆 Completed!',
                    style: TextStyle(color: AppC.green, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                )
              else
                Expanded(
                  child: ElevatedButton(
                    onPressed: doneToday ? null : _checkIn,
                    child: Text(doneToday ? '✅ Today Done' : '✓ Check-in Today'),
                  ),
                ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: AspirantStore.clearChallenge,
                child: const Text('Change'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pickerCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pick a 7-Day Personal Challenge',
            style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 10),
          for (final p in kChallengePresets)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => _start(p),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppC.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppC.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🎯 ${p.title}', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(p.sub, style: TextStyle(color: AppC.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
