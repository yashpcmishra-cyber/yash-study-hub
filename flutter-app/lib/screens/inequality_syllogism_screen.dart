import 'dart:math';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';
import '../widgets/scratchpad_overlay.dart';

class _IqItem {
  final String kind;
  final String stmt;
  final String c1;
  final String c2;
  final int ans;
  final String exp;
  const _IqItem(this.kind, this.stmt, this.c1, this.c2, this.ans, this.exp);
}

class InequalitySyllogismScreen extends StatefulWidget {
  const InequalitySyllogismScreen({super.key});

  @override
  State<InequalitySyllogismScreen> createState() => _InequalitySyllogismScreenState();
}

class _InequalitySyllogismScreenState extends State<InequalitySyllogismScreen> {
  static const _bankOpts = <String>[
    'Only Conclusion I follows',
    'Only Conclusion II follows',
    'Either Conclusion I or II follows',
    'Neither Conclusion I nor II follows',
    'Both Conclusions I and II follow',
  ];

  static const _syllBank = <_IqItem>[
    _IqItem(
      'SYLLOGISM',
      'All Banks are Offices. Some Offices are Digital. No Digital is Slow.',
      'I. Some Offices are not Slow.',
      'II. All Banks being Digital is a possibility.',
      4,
      'Some Offices are Digital and No Digital is Slow → that part of Offices is not Slow (I follows). No direct negative link between Banks and Digital → All Banks being Digital is possible (II follows).',
    ),
    _IqItem(
      'SYLLOGISM',
      'Some Rivers are Lakes. No Lake is Ocean. All Oceans are Deep.',
      'I. Some Rivers are not Oceans.',
      'II. All Deep are Lakes.',
      0,
      'Rivers that are Lakes cannot be Oceans (I follows). No Lake is Ocean → All Deep cannot be Lakes (II fails).',
    ),
    _IqItem(
      'SYLLOGISM',
      'Only a few Pens are Pencils. All Pencils are Erasers.',
      'I. Some Pens are Erasers.',
      'II. All Pens can never be Pencils.',
      4,
      '"Only a few" = Some + Some Not. Some Pens are Pencils & All Pencils are Erasers → Some Pens are Erasers (I follows). Since Some Pens are NOT Pencils, All Pens can never be Pencils (II follows).',
    ),
    _IqItem(
      'SYLLOGISM',
      'Some Apples are Mangoes. Some Mangoes are Grapes.',
      'I. Some Apples are Grapes.',
      'II. No Apple is Grape.',
      2,
      'Both conclusions are individually uncertain with identical elements forming a complementary Some + No pair → Either I or II follows.',
    ),
    _IqItem(
      'SYLLOGISM',
      'All Trains are Fast. Some Fast are Metro. No Metro is Bus.',
      'I. Some Trains are Metro.',
      'II. No Train is Bus.',
      3,
      'No definite relation exists between Trains & Metro or Trains & Bus → Neither I nor II follows.',
    ),
    _IqItem(
      'SYLLOGISM',
      'Only a few Books are Pages. Some Pages are Notes. No Note is Blank.',
      'I. Some Pages are not Blank.',
      'II. All Books can be Pages.',
      0,
      'Pages that are Notes cannot be Blank (I follows). "Only a few Books are Pages" means some Books are NOT Pages, so All Books can never be Pages (II fails).',
    ),
  ];

  final _rng = Random();
  final _scratch = ScratchpadController();
  String _mode = 'ineq'; // 'ineq' | 'syll' | 'mix'
  late _IqItem _cur;
  int? _picked;
  int _ok = 0;
  int _tot = 0;
  int _streak = 0;
  int _si = 0;

  @override
  void initState() {
    super.initState();
    _cur = _genNext();
  }

  @override
  void dispose() {
    _scratch.dispose();
    super.dispose();
  }

  String _flip(String op) {
    if (op == '>') return '<';
    if (op == '<') return '>';
    if (op == '≥') return '≤';
    if (op == '≤') return '≥';
    return '=';
  }

  _IqItem _genIneq() {
    final vars = ['A', 'B', 'C', 'D', 'E', 'F']..shuffle(_rng);
    const ops = ['>', '≥', '=', '<', '≤'];
    final edges = List<String>.generate(4, (_) => ops[_rng.nextInt(ops.length)]);
    final stmt = '${vars[0]} ${edges[0]} ${vars[1]} ${edges[1]} ${vars[2]} ${edges[2]} ${vars[3]} ${edges[3]} ${vars[4]}';

    String evalRel(int a, int b) {
      final step = a < b ? 1 : -1;
      var gt = true, eq = true, lt = true;
      for (var i = a; i != b; i += step) {
        final op = step == 1 ? edges[i] : _flip(edges[i - 1]);
        if (op == '>') {
          eq = false;
          lt = false;
        } else if (op == '≥') {
          lt = false;
        } else if (op == '<') {
          gt = false;
          eq = false;
        } else if (op == '≤') {
          gt = false;
        }
      }
      if (gt && !eq && !lt) return '>';
      if (gt && eq && !lt) return '≥';
      if (!gt && !eq && lt) return '<';
      if (!gt && eq && lt) return '≤';
      if (!gt && eq && !lt) return '=';
      return '?';
    }

    bool chk(String r, String w) {
      if (w == '>') return r == '>';
      if (w == '<') return r == '<';
      if (w == '=') return r == '=';
      if (w == '≥') return r == '>' || r == '≥' || r == '=';
      return r == '<' || r == '≤' || r == '=';
    }

    var p1a = 0, p1b = 3, p2a = 1, p2b = 4;
    var w1 = ops[_rng.nextInt(5)];
    var w2 = ops[_rng.nextInt(5)];
    final r03 = evalRel(0, 3);
    if ((r03 == '≥' || r03 == '≤') && _rng.nextDouble() < 0.45) {
      p2a = 0;
      p2b = 3;
      w1 = r03 == '≥' ? '>' : '<';
      w2 = '=';
    }

    final r1 = evalRel(p1a, p1b);
    final r2 = evalRel(p2a, p2b);
    final ok1 = chk(r1, w1);
    final ok2 = chk(r2, w2);
    var eo = false;
    if (!ok1 && !ok2 && p1a == p2a && p1b == p2b) {
      final pair = [w1, w2]..sort();
      final joined = pair.join(',');
      if ((r1 == '≥' && joined == '=,>') || (r1 == '≤' && joined == '<,=')) eo = true;
    }
    final ans = (ok1 && ok2) ? 4 : (ok1 ? 0 : (ok2 ? 1 : (eo ? 2 : 3)));
    final t1 = r1 == '?' ? 'opposite signs (no definite link)' : '${vars[p1a]} $r1 ${vars[p1b]}';
    final t2 = r2 == '?' ? 'opposite signs (no definite link)' : '${vars[p2a]} $r2 ${vars[p2b]}';
    final exp = '${vars[p1a]} & ${vars[p1b]}: $t1 → I is ${ok1 ? 'TRUE' : 'FALSE'}. '
        '${vars[p2a]} & ${vars[p2b]}: $t2 → II is ${ok2 ? 'TRUE' : 'FALSE'}.'
        '${eo ? ' Exact relation is ≥/≤ with complementary >/< and = pair → Either–Or!' : ''}';

    return _IqItem('INEQUALITY', stmt, 'I. ${vars[p1a]} $w1 ${vars[p1b]}', 'II. ${vars[p2a]} $w2 ${vars[p2b]}', ans, exp);
  }

  _IqItem _genNext() {
    final isIneq = _mode == 'ineq' || (_mode == 'mix' && _rng.nextDouble() < 0.55);
    if (isIneq) return _genIneq();
    final item = _syllBank[_si % _syllBank.length];
    _si++;
    return item;
  }

  void _next([String? newMode]) {
    setState(() {
      if (newMode != null) _mode = newMode;
      _cur = _genNext();
      _picked = null;
    });
  }

  void _pick(int i) {
    if (_picked != null) return;
    final right = i == _cur.ans;
    setState(() {
      _picked = i;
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

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 600;
    return Scaffold(
      backgroundColor: AppC.bg,
      appBar: AppBar(
        title: const Text('⚖️ Inequality & Syllogism'),
        actions: [
          IconButton(
            tooltip: 'Rough Sheet / Scratchpad',
            icon: const Icon(Icons.draw_rounded),
            onPressed: () => _scratch.toggle(),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  _pill('Score: $_ok/$_tot'),
                  const SizedBox(width: 8),
                  _pill('Streak: $_streak 🔥'),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _next,
                    style: ElevatedButton.styleFrom(backgroundColor: AppC.gold, foregroundColor: AppC.onGold),
                    child: const Text('Next →', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _modeBtn('Inequality', 'ineq'),
                  _modeBtn('Syllogism', 'syll'),
                  _modeBtn('Mix Drill', 'mix'),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppC.card2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppC.line, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('STATEMENTS (${_cur.kind})', style: TextStyle(color: AppC.accent, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                    const SizedBox(height: 6),
                    Text(_cur.stmt, style: TextStyle(color: AppC.text, fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (wide)
                Row(
                  children: [
                    Expanded(child: _concBox(_cur.c1)),
                    const SizedBox(width: 10),
                    Expanded(child: _concBox(_cur.c2)),
                  ],
                )
              else ...[
                _concBox(_cur.c1),
                const SizedBox(height: 8),
                _concBox(_cur.c2),
              ],
              const SizedBox(height: 12),
              for (var i = 0; i < _bankOpts.length; i++) _optTile(i, _bankOpts[i]),
              if (_picked != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppC.goldWash,
                    borderRadius: BorderRadius.circular(11),
                    border: Border(left: BorderSide(color: AppC.amber, width: 4)),
                  ),
                  child: Text('Trick Explanation: ${_cur.exp}', style: TextStyle(color: AppC.text, fontSize: 13, height: 1.45)),
                ),
              ],
            ],
          ),
          ScratchpadOverlay(controller: _scratch),
        ],
      ),
    );
  }

  Widget _pill(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line)),
        child: Text(t, style: TextStyle(color: AppC.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );

  Widget _modeBtn(String label, String key) {
    final on = _mode == key;
    return ChoiceChip(
      label: Text(label),
      selected: on,
      selectedColor: AppC.navy,
      labelStyle: TextStyle(color: on ? Colors.white : AppC.text, fontWeight: FontWeight.w700),
      onSelected: (_) => _next(key),
    );
  }

  Widget _concBox(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line)),
        child: Text(text, style: TextStyle(color: AppC.text, fontSize: 14.5, fontWeight: FontWeight.w700)),
      );

  Widget _optTile(int i, String label) {
    final answered = _picked != null;
    final isRight = answered && i == _cur.ans;
    final isWrong = answered && _picked == i && i != _cur.ans;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: answered ? null : () => _pick(i),
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: isRight ? AppC.greenWash : (isWrong ? AppC.redWash : AppC.tile),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: isRight ? AppC.green : (isWrong ? AppC.red : AppC.line), width: (isRight || isWrong) ? 1.8 : 1.2),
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
                child: Text('${i + 1}', style: TextStyle(color: (isRight || isWrong) ? Colors.white : AppC.text, fontSize: 12, fontWeight: FontWeight.w800)),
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
