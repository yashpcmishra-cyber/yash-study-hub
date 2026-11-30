import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/study_store.dart';
import '../services/xp_store.dart';

/// 2-Minute Daily Brain Warm-up (Number Series, Squares, Odd-One-Out).
/// Roz ek naya 5-puzzle set (+15 XP daily), plus unlimited Practice mode.
class BrainWarmupScreen extends StatefulWidget {
  const BrainWarmupScreen({super.key});

  @override
  State<BrainWarmupScreen> createState() => _BrainWarmupScreenState();
}

class _BrainWarmupScreenState extends State<BrainWarmupScreen> {
  static const String _kDoneDay = 'ysh_warm_done_day';

  late List<_WarmQ> _qs;
  int _idx = 0;
  int _score = 0;
  int? _picked;
  bool _done = false;
  bool _daily = true;

  @override
  void initState() {
    super.initState();
    _start(fresh: false);
  }

  List<_WarmQ> _generate(int seed) {
    int s = seed == 0 ? 1 : seed;
    double rnd() {
      s = (s * 1664525 + 1013904223) % 4294967296;
      return s / 4294967296.0;
    }

    final list = <_WarmQ>[];
    for (var k = 0; k < 5; k++) {
      final tp = k % 3;
      if (tp == 0) {
        final a = 2 + (rnd() * 9).floor();
        final d = 3 + (rnd() * 8).floor();
        final inc = 1 + (rnd() * 4).floor();
        final arr = <int>[a];
        for (var j = 1; j < 5; j++) {
          arr.add(arr[j - 1] + d + inc * (j - 1));
        }
        final ans = arr[4];
        final opts = <int>[ans, ans + 2, ans - 3, ans + 5]..sort((x, y) => rnd() < 0.5 ? -1 : 1);
        list.add(_WarmQ(
          question: 'Next number: ${arr.take(4).join(', ')}, ?',
          options: opts,
          ansIndex: opts.indexOf(ans),
          explanation: 'Differences increase by +$inc: +$d, +${d + inc}, +${d + 2 * inc}, +${d + 3 * inc} → $ans',
        ));
      } else if (tp == 1) {
        final n = 3 + (rnd() * 7).floor();
        final arr = <int>[n * n, (n + 1) * (n + 1), (n + 2) * (n + 2), (n + 3) * (n + 3)];
        final ans = (n + 4) * (n + 4);
        final opts = <int>[ans, ans - 2, ans + 4, ans + 11]..sort((x, y) => rnd() < 0.5 ? -1 : 1);
        list.add(_WarmQ(
          question: 'Complete the series: ${arr.join(', ')}, ?',
          options: opts,
          ansIndex: opts.indexOf(ans),
          explanation: 'Squares of consecutive numbers: $n², ${n + 1}², ${n + 2}², ${n + 3}², ${n + 4}² = $ans',
        ));
      } else {
        final base = 3 + (rnd() * 6).floor();
        final odd = base * 5 + 2;
        final arr = <int>[base * 2, base * 3, base * 4, odd]..sort((x, y) => rnd() < 0.5 ? -1 : 1);
        list.add(_WarmQ(
          question: 'Find the Odd One Out: ${arr.join(', ')}',
          options: arr,
          ansIndex: arr.indexOf(odd),
          explanation: 'All others are multiples of $base; $odd is not.',
        ));
      }
    }
    return list;
  }

  void _start({required bool fresh}) {
    final dk = StudyStore.today().replaceAll('-', '');
    final seed = fresh ? DateTime.now().millisecondsSinceEpoch % 999999 : (int.tryParse(dk) ?? 20261130);
    setState(() {
      _qs = _generate(seed);
      _idx = 0;
      _score = 0;
      _picked = null;
      _done = false;
      _daily = !fresh;
    });
  }

  void _pick(int j) {
    if (_picked != null) return;
    setState(() {
      _picked = j;
      if (j == _qs[_idx].ansIndex) _score++;
    });
  }

  Future<void> _next() async {
    if (_idx < _qs.length - 1) {
      setState(() {
        _idx++;
        _picked = null;
      });
      return;
    }
    setState(() => _done = true);
    if (_daily) {
      try {
        final p = await SharedPreferences.getInstance();
        final today = StudyStore.today();
        if (p.getString(_kDoneDay) != today) {
          await p.setString(_kDoneDay, today);
          await XpStore.add(15);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('🧩 Daily Warm-up Done! +15 XP')),
            );
          }
        }
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Brain Warm-up / ब्रेन वॉर्म-अप')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_done)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppC.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppC.line),
              ),
              child: Column(
                children: [
                  Text('$_score / ${_qs.length}', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 28)),
                  const SizedBox(height: 6),
                  Text('Brain Warm-up Complete! 🔥', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _start(fresh: true),
                    child: const Text('Practice 5 More / और अभ्यास'),
                  ),
                ],
              ),
            )
          else
            _buildQuestionCard(_qs[_idx]),
          const SizedBox(height: 12),
          Text(
            'Padhai shuru karne se pehle 2-minute logic warm-up (+15 XP daily).',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppC.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(_WarmQ q) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Puzzle ${_idx + 1} / ${_qs.length}  •  Score: $_score', style: TextStyle(color: AppC.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Text(q.question, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 14),
          for (var j = 0; j < q.options.length; j++)
            GestureDetector(
              onTap: () => _pick(j),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _picked == null
                      ? AppC.card2
                      : (j == q.ansIndex ? AppC.greenWash : (j == _picked ? AppC.redWash : AppC.card2)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _picked == null
                        ? AppC.line
                        : (j == q.ansIndex ? AppC.green : (j == _picked ? AppC.red : AppC.line)),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: AppC.panel,
                      child: Text(String.fromCharCode(65 + j), style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                    const SizedBox(width: 10),
                    Text('${q.options[j]}', style: TextStyle(color: AppC.text, fontWeight: FontWeight.w600, fontSize: 15)),
                  ],
                ),
              ),
            ),
          if (_picked != null) ...[
            const SizedBox(height: 6),
            Text('💡 ${q.explanation}', style: TextStyle(color: AppC.muted, fontSize: 12.5, height: 1.4)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _next,
                child: Text(_idx < _qs.length - 1 ? 'Next →' : 'Finish ✓'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarmQ {
  final String question;
  final List<int> options;
  final int ansIndex;
  final String explanation;
  const _WarmQ({
    required this.question,
    required this.options,
    required this.ansIndex,
    required this.explanation,
  });
}
