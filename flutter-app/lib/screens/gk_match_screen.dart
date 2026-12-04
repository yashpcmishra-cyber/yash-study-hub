import 'dart:math';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

class _GkPair {
  final String left;
  final String right;
  const _GkPair(this.left, this.right);
}

class _RightChoice {
  final int pairIndex;
  final String text;
  const _RightChoice(this.pairIndex, this.text);
}

/// Tap-to-Match Static GK & Banking Game (4 packs, 5 pairs/round, +5 XP/round).
/// 100% local, 0 Firestore reads/writes. Matches Web #/gkmatch.
class GkMatchScreen extends StatefulWidget {
  const GkMatchScreen({super.key});

  @override
  State<GkMatchScreen> createState() => _GkMatchScreenState();
}

class _GkMatchScreenState extends State<GkMatchScreen> {
  static const Map<String, List<_GkPair>> _packs = <String, List<_GkPair>>{
    'hq': <_GkPair>[
      _GkPair('RBI', 'Mumbai'),
      _GkPair('SEBI', 'Mumbai'),
      _GkPair('NABARD', 'Mumbai'),
      _GkPair('SIDBI', 'Lucknow'),
      _GkPair('IRDAI', 'Hyderabad'),
      _GkPair('IMF', 'Washington D.C.'),
      _GkPair('World Bank', 'Washington D.C.'),
      _GkPair('ADB', 'Manila'),
      _GkPair('WTO', 'Geneva'),
      _GkPair('WHO', 'Geneva'),
    ],
    'park': <_GkPair>[
      _GkPair('Jim Corbett', 'Uttarakhand'),
      _GkPair('Kaziranga', 'Assam'),
      _GkPair('Gir Forest', 'Gujarat'),
      _GkPair('Kanha', 'Madhya Pradesh'),
      _GkPair('Ranthambore', 'Rajasthan'),
      _GkPair('Sundarbans', 'West Bengal'),
      _GkPair('Periyar', 'Kerala'),
      _GkPair('Bandipur', 'Karnataka'),
      _GkPair('Simlipal', 'Odisha'),
      _GkPair('Dachigam', 'Jammu & Kashmir'),
    ],
    'dam': <_GkPair>[
      _GkPair('Tehri Dam', 'Bhagirathi'),
      _GkPair('Bhakra Nangal', 'Sutlej'),
      _GkPair('Hirakud Dam', 'Mahanadi'),
      _GkPair('Sardar Sarovar', 'Narmada'),
      _GkPair('Nagarjuna Sagar', 'Krishna'),
      _GkPair('Mettur Dam', 'Kaveri'),
      _GkPair('Indira Sagar', 'Narmada'),
      _GkPair('Salal Dam', 'Chenab'),
    ],
    'art': <_GkPair>[
      _GkPair('Article 14', 'Equality before Law'),
      _GkPair('Article 17', 'Abolition of Untouchability'),
      _GkPair('Article 21', 'Right to Life'),
      _GkPair('Article 32', 'Constitutional Remedies'),
      _GkPair('Article 40', 'Village Panchayats'),
      _GkPair('Article 51A', 'Fundamental Duties'),
      _GkPair('Article 110', 'Money Bill'),
      _GkPair('Article 280', 'Finance Commission'),
      _GkPair('Article 324', 'Election Commission'),
      _GkPair('Article 352', 'National Emergency'),
    ],
  };

  final Random _rng = Random();
  String _pack = 'hq';
  List<_GkPair> _pairs = const <_GkPair>[];
  List<_RightChoice> _rights = const <_RightChoice>[];
  int? _selLeft;
  final Set<int> _done = <int>{};
  int _mistakes = 0;
  int _wins = 0;

  @override
  void initState() {
    super.initState();
    _startRound('hq');
  }

  void _startRound([String? pack]) {
    if (pack != null) _pack = pack;
    final src = List<_GkPair>.from(_packs[_pack] ?? _packs['hq']!)..shuffle(_rng);
    // Avoid duplicate right values in the same 5-pair round (e.g. Mumbai/Geneva)
    final pick = <_GkPair>[];
    final usedRight = <String>{};
    for (final p in src) {
      if (usedRight.add(p.right)) {
        pick.add(p);
        if (pick.length == 5) break;
      }
    }
    final rights = List<_RightChoice>.generate(
      pick.length,
      (i) => _RightChoice(i, pick[i].right),
    )..shuffle(_rng);

    setState(() {
      _pairs = pick;
      _rights = rights;
      _selLeft = null;
      _done.clear();
      _mistakes = 0;
    });
  }

  void _tapLeft(int i) {
    if (_done.contains(i)) return;
    setState(() => _selLeft = i);
  }

  void _tapRight(int ri) {
    if (_selLeft == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle left side se ek item select karein'), duration: Duration(seconds: 1)),
      );
      return;
    }
    final choice = _rights[ri];
    if (_done.contains(choice.pairIndex)) return;
    if (choice.pairIndex == _selLeft) {
      setState(() {
        _done.add(choice.pairIndex);
        _selLeft = null;
      });
      if (_done.length == _pairs.length) {
        setState(() => _wins++);
        XpStore.add(5);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🎉 Round Cleared! +5 XP'), duration: Duration(seconds: 2)),
        );
      }
    } else {
      setState(() => _mistakes++);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Wrong match — try again'), duration: Duration(milliseconds: 900)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allDone = _pairs.isNotEmpty && _done.length == _pairs.length;
    const tabs = <List<String>>[
      ['hq', '🏦 HQ & Orgs'],
      ['park', '🌳 Nat. Parks'],
      ['dam', '💧 Dams & Rivers'],
      ['art', '🏛️ Polity Articles'],
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('🧩 Tap-to-Match Static GK')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: tabs.map((t) {
              return ChoiceChip(
                label: Text(t[1]),
                selected: _pack == t[0],
                onSelected: (_) => _startRound(t[0]),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            'Matched: ${_done.length}/${_pairs.length} · Mistakes: $_mistakes · Rounds Won: 🏆 $_wins',
            style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: List<Widget>.generate(_pairs.length, (i) {
                          final matched = _done.contains(i);
                          final selected = _selLeft == i;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () => _tapLeft(i),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                decoration: BoxDecoration(
                                  color: matched
                                      ? AppC.greenWash
                                      : selected
                                          ? AppC.accent
                                          : AppC.card2,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: matched
                                        ? AppC.green
                                        : selected
                                            ? AppC.accent
                                            : AppC.line,
                                  ),
                                ),
                                child: Text(
                                  '${matched ? '✅ ' : ''}${_pairs[i].left}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: selected
                                        ? (AppTheme.effectiveLight ? Colors.white : AppC.onGold)
                                        : AppC.text,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: List<Widget>.generate(_rights.length, (ri) {
                          final r = _rights[ri];
                          final matched = _done.contains(r.pairIndex);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () => _tapRight(ri),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                decoration: BoxDecoration(
                                  color: matched ? AppC.greenWash : AppC.card2,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: matched ? AppC.green : AppC.line),
                                ),
                                child: Text(
                                  '${matched ? '✅ ' : ''}${r.text}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppC.text,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
                if (allDone) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _startRound(),
                      child: const Text('Next Round / अगला राउंड →'),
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
