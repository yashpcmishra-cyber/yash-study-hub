import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

/// Alphabet Position (A=1..Z=26) & Opposite-Letter (A<->Z) Speed Trainer.
/// 100% local, 0 Firestore reads/writes. Matches Web #/alpha.
class AlphabetTrainerScreen extends StatefulWidget {
  const AlphabetTrainerScreen({super.key});

  @override
  State<AlphabetTrainerScreen> createState() => _AlphabetTrainerScreenState();
}

class _AlphabetTrainerScreenState extends State<AlphabetTrainerScreen> {
  static const String _abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _kBest = 'ysh_alpha_best';
  final Random _rng = Random();

  String _mode = 'a2n'; // 'a2n' | 'n2a' | 'opp'
  bool _showTable = false;
  String _prompt = '';
  List<String> _opts = const <String>[];
  int _correctIdx = 0;
  String _exp = '';
  int? _picked;
  int _ok = 0;
  int _tot = 0;
  int _streak = 0;
  int _best = 0;

  @override
  void initState() {
    super.initState();
    _loadBest();
    _nextQuestion();
  }

  Future<void> _loadBest() async {
    try {
      final p = await SharedPreferences.getInstance();
      final b = p.getInt(_kBest) ?? 0;
      if (mounted) setState(() => _best = b);
    } catch (_) {}
  }

  Future<void> _saveBest(int b) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kBest, b);
    } catch (_) {}
  }

  void _nextQuestion() {
    final idx = _rng.nextInt(26);
    final ch = _abc[idx];
    final num = idx + 1;
    final opp = _abc[25 - idx];

    String prompt;
    String correct;
    final set = <String>{};

    if (_mode == 'a2n') {
      prompt = 'Position of letter "$ch" = ?';
      correct = '$num';
      set.add(correct);
      while (set.length < 4) {
        final delta = (_rng.nextInt(5) + 1) * (_rng.nextBool() ? 1 : -1);
        final cand = (num + delta).clamp(1, 26);
        set.add('$cand');
      }
    } else if (_mode == 'n2a') {
      prompt = 'Which letter is at position #$num?';
      correct = ch;
      set.add(correct);
      while (set.length < 4) {
        set.add(_abc[_rng.nextInt(26)]);
      }
    } else {
      prompt = 'Opposite pair of "$ch" (A↔Z) = ?';
      correct = opp;
      set.add(correct);
      while (set.length < 4) {
        set.add(_abc[_rng.nextInt(26)]);
      }
    }

    final arr = set.toList()..shuffle(_rng);
    setState(() {
      _picked = null;
      _prompt = prompt;
      _opts = arr;
      _correctIdx = arr.indexOf(correct);
      _exp = '$ch = $num · Opposite: $ch ↔ $opp';
    });
  }

  void _pick(int i) {
    if (_picked != null) return;
    final right = i == _correctIdx;
    setState(() {
      _picked = i;
      _tot++;
      if (right) {
        _ok++;
        _streak++;
        if (_streak > _best) {
          _best = _streak;
          _saveBest(_best);
        }
      } else {
        _streak = 0;
      }
    });
    if (right) {
      XpStore.add(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🔤 Alphabet Speed Trainer')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('A → 1'),
                selected: _mode == 'a2n',
                onSelected: (_) {
                  _mode = 'a2n';
                  _nextQuestion();
                },
              ),
              ChoiceChip(
                label: const Text('1 → A'),
                selected: _mode == 'n2a',
                onSelected: (_) {
                  _mode = 'n2a';
                  _nextQuestion();
                },
              ),
              ChoiceChip(
                label: const Text('A ↔ Z Opposite'),
                selected: _mode == 'opp',
                onSelected: (_) {
                  _mode = 'opp';
                  _nextQuestion();
                },
              ),
              FilterChip(
                label: const Text('📋 Table'),
                selected: _showTable,
                onSelected: (v) => setState(() => _showTable = v),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Score: $_ok/$_tot · Streak: 🔥 $_streak · Best: $_best',
            style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          if (_showTable) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppC.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppC.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick Cheat-Sheet (EJOTY: 5, 10, 15, 20, 25)',
                    style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: List<Widget>.generate(13, (i) {
                      final left = _abc[i];
                      final right = _abc[25 - i];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppC.card2,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$left=${i + 1} ↔ $right=${26 - i}',
                          style: TextStyle(color: AppC.text, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              children: [
                Text(
                  _prompt,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.accent, fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.2,
                  children: List<Widget>.generate(_opts.length, (i) {
                    Color bg = AppC.card2;
                    Color border = AppC.line;
                    if (_picked != null) {
                      if (i == _correctIdx) {
                        bg = AppC.greenWash;
                        border = AppC.green;
                      } else if (i == _picked) {
                        bg = AppC.redWash;
                        border = AppC.red;
                      }
                    }
                    return InkWell(
                      onTap: () => _pick(i),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border, width: 1.5),
                        ),
                        child: Text(
                          _opts[i],
                          style: TextStyle(color: AppC.text, fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                    );
                  }),
                ),
                if (_picked != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppC.card2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_picked == _correctIdx ? '✅ Fast & Correct!' : '❌ Try Again'} — $_exp',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppC.text, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _nextQuestion,
                      child: const Text('Next / अगला →'),
                    ),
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
