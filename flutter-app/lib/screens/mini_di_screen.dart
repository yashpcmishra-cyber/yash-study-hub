import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';
import '../widgets/scratchpad_overlay.dart';

class _DiRow {
  final String label;
  final List<int> vals;
  const _DiRow(this.label, this.vals);
}

class _DiQ {
  final String type;
  final String question;
  final List<String> options;
  final int ansIdx;
  final String exp;
  const _DiQ(this.type, this.question, this.options, this.ansIdx, this.exp);
}

class MiniDiScreen extends StatefulWidget {
  const MiniDiScreen({super.key});

  @override
  State<MiniDiScreen> createState() => _MiniDiScreenState();
}

class _MiniDiScreenState extends State<MiniDiScreen> {
  static const _templates = <Map<String, dynamic>>[
    {
      'title': 'Units Sold by 5 Branches (in hundreds)',
      'rows': ['Delhi', 'Lucknow', 'Jaipur', 'Patna', 'Bhopal'],
      'cols': ['Product A', 'Product B', 'Product C'],
    },
    {
      'title': 'Students Appeared in Exam (5 Years)',
      'rows': ['2021', '2022', '2023', '2024', '2025'],
      'cols': ['Banking', 'SSC', 'Railways'],
    },
    {
      'title': 'Monthly Factory Production (in tonnes)',
      'rows': ['Jan', 'Feb', 'Mar', 'Apr', 'May'],
      'cols': ['Plant X', 'Plant Y', 'Plant Z'],
    },
  ];

  final _rng = Random();
  final _scratch = ScratchpadController();
  Timer? _timer;

  String _title = '';
  List<String> _cols = const [];
  List<_DiRow> _rows = const [];
  List<_DiQ> _qs = const [];
  int _qi = 0;
  int? _picked;
  int _sec = 30;
  int _ok = 0;
  int _tot = 0;
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    _newSet();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scratch.dispose();
    super.dispose();
  }

  int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);
  int _randStep(int min, int max, int step) => min + _rng.nextInt(((max - min) ~/ step) + 1) * step;

  List<String> _uniq4(String ans, List<String> cands) {
    final s = <String>{ans};
    for (final c in cands) {
      if (s.length >= 4) break;
      s.add(c);
    }
    var k = 1;
    while (s.length < 4) {
      s.add('${k++}');
    }
    final list = s.toList()..shuffle(_rng);
    return list;
  }

  void _newSet() {
    final tpl = _templates[_rng.nextInt(_templates.length)];
    final rNames = List<String>.from(tpl['rows'] as List);
    final cNames = List<String>.from(tpl['cols'] as List);
    final rows = rNames
        .map((r) => _DiRow(r, [_randStep(40, 140, 10), _randStep(40, 140, 10), _randStep(40, 140, 10)]))
        .toList();

    if (rows[0].vals[0] == rows[3].vals[1]) {
      rows[3] = _DiRow(rows[3].label, [rows[3].vals[0], rows[3].vals[1] + 20, rows[3].vals[2]]);
    }
    if (rows[1].vals[0] == rows[2].vals[1]) {
      rows[2] = _DiRow(rows[2].label, [rows[2].vals[0], rows[2].vals[1] + 10, rows[2].vals[2]]);
    }

    // Q1: Ratio
    final v1 = rows[0].vals[0];
    final v2 = rows[3].vals[1];
    final g = _gcd(v1, v2);
    final rAns = '${v1 ~/ g} : ${v2 ~/ g}';
    final rOpts = _uniq4(rAns, [
      '${v2 ~/ g} : ${v1 ~/ g}',
      '${v1 ~/ g + 1} : ${v2 ~/ g}',
      '${v1 ~/ g} : ${v2 ~/ g + 2}',
      '${v1 ~/ g + 2} : ${v2 ~/ g + 1}',
    ]);

    // Q2: Average
    final sum0 = rows.fold<int>(0, (s, d) => s + d.vals[0]);
    final avg0 = double.parse((sum0 / rows.length).toStringAsFixed(1));
    final aAns = avg0 % 1 == 0 ? '${avg0.toInt()}' : '$avg0';
    String fmtN(double v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);
    final aOpts = _uniq4(aAns, [fmtN(avg0 + 6), fmtN(max(1, avg0 - 4)), fmtN(avg0 + 12), fmtN(avg0 + 8)]);

    // Q3: % More/Less
    final base = rows[1].vals[0];
    final comp = rows[2].vals[1];
    final pct = double.parse((((comp - base) / base) * 100).toStringAsFixed(1));
    final dir = pct >= 0 ? 'more' : 'less';
    final ap = pct.abs();
    final pAns = '${fmtN(ap)}% $dir';
    final pOpts = _uniq4(pAns, [
      '${fmtN(ap + 5)}% $dir',
      '${fmtN(ap)}% ${dir == 'more' ? 'less' : 'more'}',
      '${fmtN(ap + 9.5)}% $dir',
      '${fmtN(max(1.5, ap - 4.5))}% $dir',
    ]);

    // Q4: Total Difference
    final sum1 = rows.fold<int>(0, (s, d) => s + d.vals[1]);
    final sum2 = rows.fold<int>(0, (s, d) => s + d.vals[2]);
    final diff = (sum1 - sum2).abs();
    final dAns = '$diff';
    final dOpts = _uniq4(dAns, ['${diff + 20}', '${diff + 10}', '${diff + 35}', '${diff + 50}']);

    setState(() {
      _title = tpl['title'] as String;
      _cols = cNames;
      _rows = rows;
      _qs = [
        _DiQ(
          'RATIO',
          'What is the respective ratio of ${cNames[0]} in ${rows[0].label} to ${cNames[1]} in ${rows[3].label}?',
          rOpts,
          rOpts.indexOf(rAns),
          '${cNames[0]} (${rows[0].label}) = $v1, ${cNames[1]} (${rows[3].label}) = $v2. Dividing by HCF ($g) → $rAns.',
        ),
        _DiQ(
          'AVERAGE',
          'What is the average of ${cNames[0]} across all 5 entries?',
          aOpts,
          aOpts.indexOf(aAns),
          'Total = ${rows.map((d) => d.vals[0]).join(' + ')} = $sum0. Average = $sum0 / 5 = $aAns.',
        ),
        _DiQ(
          'PERCENTAGE CHANGE',
          '${cNames[1]} in ${rows[2].label} is approximately what % more or less than ${cNames[0]} in ${rows[1].label}?',
          pOpts,
          pOpts.indexOf(pAns),
          'Diff = |$comp − $base| = ${(comp - base).abs()}. Required % = (${(comp - base).abs()} / $base) × 100 = $pAns.',
        ),
        _DiQ(
          'TOTAL DIFFERENCE',
          'Find the absolute difference between the total of ${cNames[1]} and total of ${cNames[2]}.',
          dOpts,
          dOpts.indexOf(dAns),
          'Total ${cNames[1]} = $sum1, Total ${cNames[2]} = $sum2. Difference = |$sum1 − $sum2| = $diff.',
        ),
      ];
      _qi = 0;
      _picked = null;
      _sec = 30;
    });
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _picked != null) {
        t.cancel();
        return;
      }
      if (_sec > 1) {
        setState(() => _sec--);
      } else {
        t.cancel();
        setState(() {
          _sec = 0;
          _picked = -1; // time up
          _tot++;
          _streak = 0;
        });
      }
    });
  }

  void _pick(int idx) {
    if (_picked != null) return;
    _timer?.cancel();
    final q = _qs[_qi];
    final right = idx == q.ansIdx;
    setState(() {
      _picked = idx;
      _tot++;
      if (right) {
        _ok++;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    if (right) XpStore.add(2);
  }

  void _next() {
    if (_qi + 1 < _qs.length) {
      setState(() {
        _qi++;
        _picked = null;
        _sec = 30;
      });
      _startTimer();
    } else {
      _newSet();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _qs[_qi];
    final wide = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      backgroundColor: AppC.bg,
      appBar: AppBar(
        title: const Text('📊 Mini DI Speed Trainer'),
        actions: [
          IconButton(
            tooltip: 'Rough Sheet / Scratchpad',
            icon: const Icon(Icons.draw_rounded),
            onPressed: () => _scratch.toggle(),
          ),
          IconButton(
            tooltip: 'New DI Set',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _newSet,
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _statPill('Score', '$_ok/$_tot'),
                  _statPill('Streak', '$_streak 🔥'),
                  _statPill('Timer', '${_sec}s'),
                  _statPill('Question', '${_qi + 1}/${_qs.length}'),
                ],
              ),
              const SizedBox(height: 12),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 11, child: _tableAndChartCard()),
                    const SizedBox(width: 12),
                    Expanded(flex: 10, child: _questionCard(q)),
                  ],
                )
              else ...[
                _tableAndChartCard(),
                const SizedBox(height: 12),
                _questionCard(q),
              ],
            ],
          ),
          ScratchpadOverlay(controller: _scratch),
        ],
      ),
    );
  }

  Widget _statPill(String k, String v) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppC.tile,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppC.line),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(color: AppC.text70, fontSize: 12, fontWeight: FontWeight.w600),
          children: [
            TextSpan(text: '$k: '),
            TextSpan(text: v, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _tableAndChartCard() {
    final maxVal = _rows.expand((r) => r.vals).fold<int>(100, (a, b) => a > b ? a : b);
    const barColors = <Color>[Color(0xFF1A3BCC), Color(0xFF0F9D58), Color(0xFFE67E22)];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.w800, fontSize: 13.5)),
          const SizedBox(height: 8),
          Table(
            border: TableBorder.all(color: AppC.line, borderRadius: BorderRadius.circular(6)),
            columnWidths: const {0: FlexColumnWidth(1.2)},
            children: [
              TableRow(
                decoration: const BoxDecoration(color: AppC.navy),
                children: [
                  _th('Category'),
                  for (final c in _cols) _th(c),
                ],
              ),
              for (var r = 0; r < _rows.length; r++)
                TableRow(
                  decoration: BoxDecoration(color: r.isEven ? AppC.tile : AppC.card2),
                  children: [
                    _td(_rows[r].label, bold: true),
                    for (final v in _rows[r].vals) _td('$v'),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (var i = 0; i < _cols.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: barColors[i], borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 5),
                    Text(_cols[i], style: TextStyle(color: AppC.text70, fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(row.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppC.text, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        for (var i = 0; i < row.vals.length; i++)
                          Container(
                            height: 14,
                            margin: const EdgeInsets.only(bottom: 2),
                            decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(4)),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: (row.vals[i] / maxVal).clamp(0.15, 1.0),
                              child: Container(
                                decoration: BoxDecoration(color: barColors[i], borderRadius: BorderRadius.circular(4)),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 5),
                                child: Text('${row.vals[i]}', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _th(String s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );

  Widget _td(String s, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Text(s, textAlign: TextAlign.center, style: TextStyle(color: AppC.text, fontSize: 12, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
      );

  Widget _questionCard(_DiQ q) {
    final timerColor = _sec <= 8 ? AppC.red : (_sec <= 15 ? AppC.amber : AppC.green);
    const keys = ['A', 'B', 'C', 'D'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _sec / 30.0,
              minHeight: 6,
              backgroundColor: AppC.card2,
              color: timerColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: AppC.navy, borderRadius: BorderRadius.circular(6)),
            child: Text(q.type, style: TextStyle(color: AppC.gold, fontSize: 10.5, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          Text(q.question, style: TextStyle(color: AppC.text, fontSize: 15, fontWeight: FontWeight.w600, height: 1.45)),
          const SizedBox(height: 12),
          for (var i = 0; i < q.options.length; i++) _optTile(keys[i], q.options[i], i, q.ansIdx),
          if (_picked != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppC.goldWash,
                borderRadius: BorderRadius.circular(10),
                border: Border(left: BorderSide(color: AppC.amber, width: 4)),
              ),
              child: Text(
                (_picked == -1 ? '⏰ Time\'s up! ' : 'Short Trick: ') + q.exp,
                style: TextStyle(color: AppC.text, fontSize: 12.5, height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _next,
              style: ElevatedButton.styleFrom(backgroundColor: AppC.gold, foregroundColor: AppC.onGold),
              child: Text(_qi + 1 < _qs.length ? 'Next Question →' : 'New DI Set →', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optTile(String key, String label, int idx, int ansIdx) {
    final answered = _picked != null;
    final isRight = answered && idx == ansIdx;
    final isWrong = answered && _picked == idx && idx != ansIdx;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: answered ? null : () => _pick(idx),
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isRight ? AppC.greenWash : (isWrong ? AppC.redWash : AppC.tile),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isRight ? AppC.green : (isWrong ? AppC.red : AppC.line),
              width: (isRight || isWrong) ? 1.8 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isRight ? AppC.green : (isWrong ? AppC.red : AppC.card2),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  key,
                  style: TextStyle(
                    color: (isRight || isWrong) ? Colors.white : AppC.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: TextStyle(color: AppC.text, fontSize: 13.5, fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}
