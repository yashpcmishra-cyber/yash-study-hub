import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

class _DrillQ {
  final String prompt;
  final List<String> opts;
  final int correctIndex;
  final String exp;
  const _DrillQ(this.prompt, this.opts, this.correctIndex, this.exp);
}

/// 100% offline Exam-Pattern Rapid Drills: Number Series, Quadratic (x vs y), %/Squares/Cubes.
class ExamRapidDrillScreen extends StatefulWidget {
  const ExamRapidDrillScreen({super.key});

  @override
  State<ExamRapidDrillScreen> createState() => _ExamRapidDrillScreenState();
}

class _ExamRapidDrillScreenState extends State<ExamRapidDrillScreen> {
  final Random _rng = Random();
  int _tab = 0; // 0 = Series, 1 = Quadratic, 2 = %/Squares/Cubes
  late _DrillQ _q;
  int? _picked;
  int _ok = 0;
  int _tot = 0;
  int _streak = 0;
  int _best = 0;

  static const List<List<String>> _fracs = [
    ['1/2', '50%'], ['1/3', '33.33%'], ['1/4', '25%'], ['1/5', '20%'],
    ['1/6', '16.67%'], ['1/7', '14.28%'], ['1/8', '12.5%'], ['1/9', '11.11%'],
    ['1/11', '9.09%'], ['1/12', '8.33%'], ['2/3', '66.67%'], ['3/4', '75%'],
    ['3/8', '37.5%'], ['5/8', '62.5%'], ['7/8', '87.5%'], ['5/6', '83.33%'],
    ['1/15', '6.67%'], ['1/16', '6.25%'], ['1/20', '5%'],
  ];

  @override
  void initState() {
    super.initState();
    _q = _genSeries();
    _loadBest();
  }

  Future<void> _loadBest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final b = prefs.getInt('ysh_edrill_best') ?? 0;
      if (mounted) setState(() => _best = b);
    } catch (_) {}
  }

  Future<void> _saveBest(int v) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('ysh_edrill_best', v);
    } catch (_) {}
  }

  _DrillQ _genSeries() {
    final tp = _rng.nextInt(5);
    final arr = <int>[];
    String exp;
    if (tp == 0) {
      final a = 4 + _rng.nextInt(15);
      final d = 3 + _rng.nextInt(9);
      final dd = 2 + _rng.nextInt(5);
      var cur = a;
      var step = d;
      for (var i = 0; i < 6; i++) {
        arr.add(cur);
        cur += step;
        step += dd;
      }
      exp = 'Difference increases by +$dd each step ($d, ${d + dd}, ${d + 2 * dd}…)';
    } else if (tp == 1) {
      final a = 2 + _rng.nextInt(6);
      final m = 2 + _rng.nextInt(2);
      final add = 1 + _rng.nextInt(5);
      var cur = a;
      for (var i = 0; i < 6; i++) {
        arr.add(cur);
        cur = cur * m + add;
      }
      exp = 'Pattern: ×$m + $add at each step';
    } else if (tp == 2) {
      final a = 5 + _rng.nextInt(12);
      final s = 2 + _rng.nextInt(4);
      var cur = a;
      for (var i = 0; i < 6; i++) {
        arr.add(cur);
        cur += (s + i) * (s + i);
      }
      exp = 'Add consecutive squares: +$s², +${s + 1}², +${s + 2}²…';
    } else if (tp == 3) {
      final a = 10 + _rng.nextInt(20);
      final b = 15 + _rng.nextInt(20);
      final d1 = 4 + _rng.nextInt(6);
      final d2 = 3 + _rng.nextInt(6);
      for (var i = 0; i < 6; i++) {
        arr.add(i.isEven ? a + (i ~/ 2) * d1 : b + (i ~/ 2) * d2);
      }
      exp = 'Alternating series: odd terms +$d1, even terms +$d2';
    } else {
      final a = 3 + _rng.nextInt(10);
      var cur = a;
      for (var i = 0; i < 6; i++) {
        arr.add(cur);
        cur += (i + 1) * (i + 2);
      }
      exp = 'Add n(n+1): +2, +6, +12, +20, +30';
    }
    final ans = arr[5];
    final set = <int>{ans};
    while (set.length < 4) {
      final off = (1 + _rng.nextInt(7)) * (_rng.nextBool() ? 1 : -1);
      if (ans + off > 0) set.add(ans + off);
    }
    final opts = set.toList()..shuffle(_rng);
    return _DrillQ(
      'Find the missing number / लुप्त संख्या खोजें:\n${arr.take(5).join(', ')}, ?',
      opts.map((e) => e.toString()).toList(),
      opts.indexOf(ans),
      exp,
    );
  }

  _DrillQ _genQuad() {
    int r() => _rng.nextInt(13) - 6;
    var x1 = r(), x2 = r(), y1 = r(), y2 = r();
    if (x1 == 0 && x2 == 0) x1 = 2;
    if (y1 == 0 && y2 == 0) y1 = 3;
    String eq(String v, int r1, int r2) {
      final b = -(r1 + r2);
      final c = r1 * r2;
      final bs = b == 0 ? '' : (b > 0 ? ' + $b$v' : ' − ${b.abs()}$v');
      final cs = c == 0 ? '' : (c > 0 ? ' + $c' : ' − ${c.abs()}');
      return '$v²$bs$cs = 0';
    }
    final gt = x1 > y1 && x1 > y2 && x2 > y1 && x2 > y2;
    final ge = x1 >= y1 && x1 >= y2 && x2 >= y1 && x2 >= y2;
    final lt = x1 < y1 && x1 < y2 && x2 < y1 && x2 < y2;
    final le = x1 <= y1 && x1 <= y2 && x2 <= y1 && x2 <= y2;
    final ci = gt ? 0 : (ge ? 1 : (lt ? 2 : (le ? 3 : 4)));
    const opts = ['x > y', 'x ≥ y', 'x < y', 'x ≤ y', 'x = y or CND (No relation)'];
    return _DrillQ(
      'Compare roots / मूलों की तुलना करें:\nI.  ${eq('x', x1, x2)}\nII. ${eq('y', y1, y2)}',
      opts,
      ci,
      'Roots of x = ($x1, $x2) | Roots of y = ($y1, $y2) → ${opts[ci]}',
    );
  }

  _DrillQ _genTable() {
    final m = _rng.nextInt(3);
    if (m == 0) {
      final p = _fracs[_rng.nextInt(_fracs.length)];
      final pool = <String>{p[1]};
      while (pool.length < 4) {
        pool.add(_fracs[_rng.nextInt(_fracs.length)][1]);
      }
      final opts = pool.toList()..shuffle(_rng);
      return _DrillQ('Fraction to Percentage:\n${p[0]} = ?', opts, opts.indexOf(p[1]), '${p[0]} = ${p[1]}');
    } else if (m == 1) {
      final n = 11 + _rng.nextInt(29);
      final ans = n * n;
      final pool = <int>{ans};
      while (pool.length < 4) {
        final o = (1 + _rng.nextInt(4)) * (_rng.nextBool() ? 1 : -1);
        pool.add((n + o) * (n + o));
      }
      final opts = pool.map((e) => e.toString()).toList()..shuffle(_rng);
      return _DrillQ('Quick Square:\n$n² = ?', opts, opts.indexOf('$ans'), '$n × $n = $ans');
    } else {
      final n = 6 + _rng.nextInt(15);
      final ans = n * n * n;
      final pool = <int>{ans};
      while (pool.length < 4) {
        final o = (1 + _rng.nextInt(3)) * (_rng.nextBool() ? 1 : -1);
        if (n + o > 1) pool.add((n + o) * (n + o) * (n + o));
      }
      final opts = pool.map((e) => e.toString()).toList()..shuffle(_rng);
      return _DrillQ('Quick Cube:\n$n³ = ?', opts, opts.indexOf('$ans'), '$n × $n × $n = $ans');
    }
  }

  void _next() {
    setState(() {
      _picked = null;
      _q = _tab == 1 ? _genQuad() : (_tab == 2 ? _genTable() : _genSeries());
    });
  }

  void _pick(int i) {
    if (_picked != null) return;
    setState(() {
      _picked = i;
      _tot++;
      if (i == _q.correctIndex) {
        _ok++;
        _streak++;
        if (_streak > _best) {
          _best = _streak;
          _saveBest(_best);
        }
        XpStore.add(2);
      } else {
        _streak = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['🔢 Number Series', '📐 Quadratic', '⚡ % / Squares'];
    return Scaffold(
      appBar: AppBar(title: const Text('🔢 Exam-Pattern Rapid Drills')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: List.generate(3, (i) {
              final on = _tab == i;
              return ChoiceChip(
                label: Text(labels[i]),
                selected: on,
                onSelected: (_) {
                  _tab = i;
                  _next();
                },
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            'Score: $_ok/$_tot · Streak: 🔥 $_streak · Best: $_best',
            style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_q.prompt, style: TextStyle(color: AppC.text, fontSize: 15.5, fontWeight: FontWeight.bold, height: 1.45)),
                const SizedBox(height: 12),
                ...List.generate(_q.opts.length, (i) {
                  Color bg = AppC.card2;
                  Color bd = AppC.line;
                  if (_picked != null) {
                    if (i == _q.correctIndex) {
                      bg = AppC.greenWash;
                      bd = AppC.green;
                    } else if (i == _picked) {
                      bg = AppC.redWash;
                      bd = AppC.red;
                    }
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => _pick(i),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: bd),
                        ),
                        child: Text(
                          '${'ABCDE'[i]}. ${_q.opts[i]}',
                          style: TextStyle(color: AppC.text, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  );
                }),
                if (_picked != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '${_picked == _q.correctIndex ? '✅ Correct!' : '❌ Incorrect'}\n${_q.exp}',
                      style: TextStyle(color: AppC.text, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _next,
                    child: const Text('Next Question / अगला सवाल →'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
