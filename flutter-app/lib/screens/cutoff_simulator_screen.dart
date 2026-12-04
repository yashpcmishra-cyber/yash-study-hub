import 'package:flutter/material.dart';
import '../app_colors.dart';

/// Cutoff & Safe-Attempt Simulator (100% local, 0 Firestore calls).
/// Matches Web #/cutoff.
class CutoffSimulatorScreen extends StatefulWidget {
  const CutoffSimulatorScreen({super.key});

  @override
  State<CutoffSimulatorScreen> createState() => _CutoffSimulatorScreenState();
}

class _CutoffSimulatorScreenState extends State<CutoffSimulatorScreen> {
  double _tot = 100;
  double _att = 78;
  double _acc = 85;
  double _cut = 68;
  double _neg = 0.25;

  @override
  Widget build(BuildContext context) {
    final tot = _tot.round();
    final att = _att.round().clamp(5, tot);
    final acc = _acc.round();
    final cut = _cut.round().clamp(10, tot);

    final cor = (att * acc / 100.0).round();
    final wrg = att - cor;
    final net = cor * 1.0 - wrg * _neg;
    final lost = wrg * _neg;
    final safe = net >= cut;

    final perAttempt = (acc / 100.0) * 1.0 - ((100 - acc) / 100.0) * _neg;
    final needAtt = perAttempt > 0 ? (cut / perAttempt).ceil() : 9999;

    return Scaffold(
      appBar: AppBar(title: const Text('🎯 Cutoff & Safe-Attempt Simulator')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: safe ? AppC.green : AppC.red, width: 1.6),
            ),
            child: Column(
              children: [
                Text('Projected Net Score', style: TextStyle(color: AppC.muted, fontSize: 12)),
                const SizedBox(height: 4),
                Text(
                  '${net.toStringAsFixed(2)} / $tot',
                  style: TextStyle(
                    color: safe ? AppC.green : AppC.red,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  safe
                      ? '✅ Safe Above Cutoff (+${(net - cut).toStringAsFixed(2)})'
                      : '⚠️ Below Cutoff (−${(cut - net).toStringAsFixed(2)})',
                  style: TextStyle(color: AppC.text, fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Correct: $cor · Wrong: $wrg · Negative Loss: −${lost.toStringAsFixed(2)}',
                  style: TextStyle(color: AppC.muted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppC.card2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    needAtt <= tot
                        ? 'At $acc% accuracy, you need at least $needAtt attempts to clear $cut.'
                        : 'At $acc% accuracy, you need higher accuracy to clear $cut.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppC.text, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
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
                _sliderRow(
                  'Total Questions',
                  '$tot',
                  _tot,
                  30,
                  200,
                  34,
                  (v) => setState(() {
                    _tot = v;
                    if (_att > _tot) _att = _tot;
                    if (_cut > _tot) _cut = _tot;
                  }),
                ),
                _sliderRow(
                  'Your Attempts',
                  '$att',
                  att.toDouble(),
                  5,
                  tot.toDouble(),
                  (tot - 5).clamp(1, 195),
                  (v) => setState(() => _att = v),
                ),
                _sliderRow(
                  'Expected Accuracy (%)',
                  '$acc%',
                  _acc,
                  40,
                  100,
                  60,
                  (v) => setState(() => _acc = v),
                ),
                _sliderRow(
                  'Target Cutoff Marks',
                  '$cut',
                  cut.toDouble(),
                  10,
                  tot.toDouble(),
                  (tot - 10).clamp(1, 190),
                  (v) => setState(() => _cut = v),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Negative:', style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    for (final n in const [0.0, 0.25, 0.33, 0.5])
                      ChoiceChip(
                        label: Text('−${n == 0 ? '0' : n}'),
                        selected: (_neg - n).abs() < 0.001,
                        onSelected: (_) => setState(() => _neg = n),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderRow(
    String label,
    String valueLabel,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: AppC.text, fontSize: 13)),
            Text(valueLabel, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 13.5)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
