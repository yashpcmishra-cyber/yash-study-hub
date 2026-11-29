import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../data/ahc_pyq_data.dart';
import '../data/daily_gyan_data.dart';

/// Spaced Repetition Vocabulary Revision (Web YSH PLUS `yVocab`).
/// Intervals: [1, 2, 4, 8, 16, 32] din, roz max 5 naye words.
/// 0 Firestore reads / writes — sab SharedPreferences me.
class VocabRevisionScreen extends StatefulWidget {
  const VocabRevisionScreen({super.key});

  @override
  State<VocabRevisionScreen> createState() => _VocabRevisionScreenState();
}

class _VocabRevisionScreenState extends State<VocabRevisionScreen> {
  static const String _kSrs = 'ysh_vocab_srs';
  static const String _kNew = 'ysh_vocab_new';
  static const List<int> _intervals = <int>[1, 2, 4, 8, 16, 32];

  late final List<GyanWord> _pool;
  Map<String, Map<String, int>> _srs = <String, Map<String, int>>{};
  int _newDay = 0;
  int _newCount = 0;
  bool _flipped = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final seen = <String>{};
    final list = <GyanWord>[];
    for (final w in [...kAhcPyqWords, ...kGyanWords]) {
      if (w.word.isNotEmpty && seen.add(w.word)) {
        list.add(w);
      }
    }
    _pool = list;
    _load();
  }

  int get _todayNum => DateTime.now().millisecondsSinceEpoch ~/ 86400000;

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final rawSrs = p.getString(_kSrs);
      final map = <String, Map<String, int>>{};
      if (rawSrs != null && rawSrs.isNotEmpty) {
        final d = jsonDecode(rawSrs);
        if (d is Map) {
          d.forEach((k, v) {
            if (v is Map) {
              map[k.toString()] = <String, int>{
                'b': (v['b'] is num) ? (v['b'] as num).toInt() : 0,
                'due': (v['due'] is num) ? (v['due'] as num).toInt() : 0,
              };
            }
          });
        }
      }
      int nd = 0;
      int nc = 0;
      final rawNew = p.getString(_kNew);
      if (rawNew != null && rawNew.isNotEmpty) {
        final d = jsonDecode(rawNew);
        if (d is Map) {
          nd = (d['day'] is num) ? (d['day'] as num).toInt() : 0;
          nc = (d['n'] is num) ? (d['n'] as num).toInt() : 0;
        }
      }
      if (!mounted) return;
      setState(() {
        _srs = map;
        _newDay = nd;
        _newCount = nc;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  GyanWord? _nextWord() {
    final d = _todayNum;
    for (final w in _pool) {
      final rec = _srs[w.word];
      if (rec != null && (rec['due'] ?? 0) <= d) return w;
    }
    final canNew = _newDay != d || _newCount < 5;
    if (canNew) {
      for (final w in _pool) {
        if (!_srs.containsKey(w.word)) return w;
      }
    }
    return null;
  }

  Future<void> _answer(GyanWord w, bool remembered) async {
    final d = _todayNum;
    final isNew = !_srs.containsKey(w.word);
    final prevB = isNew ? -1 : (_srs[w.word]?['b'] ?? 0);
    final nextB = remembered ? (prevB + 1).clamp(0, _intervals.length - 1).toInt() : 0;
    final nextSrs = Map<String, Map<String, int>>.from(_srs);
    nextSrs[w.word] = <String, int>{'b': nextB, 'due': d + _intervals[nextB]};

    int nd = _newDay;
    int nc = _newCount;
    if (isNew) {
      nc = (nd == d) ? nc + 1 : 1;
      nd = d;
    }

    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kSrs, jsonEncode(nextSrs));
      await p.setString(_kNew, jsonEncode(<String, int>{'day': nd, 'n': nc}));
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _srs = nextSrs;
      _newDay = nd;
      _newCount = nc;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _todayNum;
    final dueCount = _pool.where((x) {
      final rec = _srs[x.word];
      return rec != null && (rec['due'] ?? 0) <= d;
    }).length;
    final current = _loaded ? _nextWord() : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Vocab Revision / वोकैब')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text(
                  'Due today: $dueCount · Learned: ${_srs.length}/${_pool.length}',
                  style: TextStyle(color: AppC.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                if (current == null)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppC.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppC.line),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Aaj ka revision poora! 🎉',
                          style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 18),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'आज का रिवीज़न पूरा!',
                          style: TextStyle(color: AppC.muted, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppC.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppC.line),
                    ),
                    child: Column(
                      children: [
                        Text(
                          current.word,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 28),
                        ),
                        if (current.pos.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(current.pos, style: TextStyle(color: AppC.muted, fontSize: 12.5)),
                        ],
                        if (current.src.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(color: AppC.goldWash, borderRadius: BorderRadius.circular(12)),
                            child: Text(current.src, style: TextStyle(color: AppC.accent, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (!_flipped)
                          ElevatedButton(
                            onPressed: () => setState(() => _flipped = true),
                            child: const Text('Show meaning / अर्थ देखें'),
                          )
                        else ...[
                          if (current.hi.isNotEmpty)
                            Text(
                              current.hi,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppC.text, fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          if (current.en.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              current.en,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppC.text70, fontSize: 13.5),
                            ),
                          ],
                          if (current.example.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              current.example,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppC.muted, fontSize: 12.5, fontStyle: FontStyle.italic),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _answer(current, false),
                                  child: const Text('Bhool gaya ✗'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _answer(current, true),
                                  child: const Text('Yaad hai ✓'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Spaced repetition: yaad hone par word der se wapas aata hai, bhoolne par kal. Roz max 5 naye words.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.4),
                ),
              ],
            ),
    );
  }
}
