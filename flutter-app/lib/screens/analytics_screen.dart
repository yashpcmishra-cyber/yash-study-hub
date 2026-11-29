import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../widgets/state_views.dart';

/// Mock test Analytics: Total Tests, Average %, Best %, Latest test Rank & Percentile,
/// Last 10 tests bars, aur Subject-wise (weakest first) accuracy bars.
/// Web YSH PLUS `yAnalytics` ke exact rules & Firestore queries par chalta hai.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _attempts = <Map<String, dynamic>>[];

  bool _rankLoading = false;
  String? _rankText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int _submittedMs(Map<String, dynamic> x) {
    final s = x['submittedAt'];
    if (s is Timestamp) return s.millisecondsSinceEpoch;
    if (s is int) return s;
    return 0;
  }

  double _pct(Map<String, dynamic> x) {
    final total = (x['total'] is num) ? (x['total'] as num).toDouble() : 0.0;
    final score = (x['score'] is num) ? (x['score'] as num).toDouble() : 0.0;
    if (total <= 0) return 0.0;
    return (score / total * 100.0).clamp(0.0, 100.0).toDouble();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _rankText = null;
    });
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      if (email == null || email.isEmpty) {
        if (!mounted) return;
        setState(() {
          _attempts = <Map<String, dynamic>>[];
          _loading = false;
        });
        return;
      }
      final snap = await FirebaseFirestore.instance
          .collection('mockTestAttempts')
          .where('studentEmail', isEqualTo: email)
          .limit(300)
          .get();
      final list = snap.docs.map((d) => d.data()).toList()
        ..sort((a, b) => _submittedMs(a).compareTo(_submittedMs(b)));
      if (!mounted) return;
      setState(() {
        _attempts = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Load nahi hua: $e';
        _loading = false;
      });
    }
  }

  Future<void> _checkRank(String testId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || testId.isEmpty) return;
    setState(() {
      _rankLoading = true;
      _rankText = 'Loading…';
    });
    try {
      final snap = await FirebaseFirestore.instance
          .collection('mockScores')
          .doc(testId)
          .collection('scores')
          .limit(300)
          .get();
      QueryDocumentSnapshot<Map<String, dynamic>>? me;
      for (final d in snap.docs) {
        if (d.id == uid) {
          me = d;
          break;
        }
      }
      if (!mounted) return;
      if (me == null) {
        setState(() {
          _rankLoading = false;
          _rankText = 'Is test ka rank data nahi mila.';
        });
        return;
      }
      final myScore = (me.data()['score'] is num) ? (me.data()['score'] as num).toDouble() : 0.0;
      final all = snap.docs
          .map((d) => (d.data()['score'] is num) ? (d.data()['score'] as num).toDouble() : 0.0)
          .toList();
      final below = all.where((x) => x < myScore).length;
      final rank = all.where((x) => x > myScore).length + 1;
      final pct = all.length > 1 ? (below / (all.length - 1) * 100.0).toStringAsFixed(0) : '100';
      setState(() {
        _rankLoading = false;
        _rankText = 'Rank #$rank of ${all.length}  •  Percentile $pct';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rankLoading = false;
        _rankText = 'Load nahi hua: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics / एनालिटिक्स')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? RefreshIndicator(onRefresh: _load, child: PullableMessage(child: EmptyView(_error!)))
              : _attempts.isEmpty
                  ? RefreshIndicator(
                      onRefresh: _load,
                      child: const PullableMessage(
                        child: EmptyView('Abhi koi mock test attempt nahi hai.\nअभी कोई मॉक टेस्ट नहीं दिया।'),
                      ),
                    )
                  : _buildContent(),
    );
  }

  Widget _buildContent() {
    final a = _attempts;
    double sum = 0;
    double best = 0;
    for (final x in a) {
      final p = _pct(x);
      sum += p;
      if (p > best) best = p;
    }
    final avg = sum / a.length;
    final last = a.length > 10 ? a.sublist(a.length - 10) : a;
    final latest = a.last;
    final latestId = (latest['mockTestId'] ?? '').toString();
    final latestTitle = (latest['mockTestTitle'] ?? '').toString();

    final Map<String, List<double>> bySubject = <String, List<double>>{};
    for (final x in a) {
      final sub = ((x['subject'] ?? '').toString().trim().isEmpty) ? 'General' : x['subject'].toString().trim();
      bySubject.putIfAbsent(sub, () => <double>[]).add(_pct(x));
    }
    final subjectRows = bySubject.entries.map((e) {
      final avgSub = e.value.reduce((p, q) => p + q) / e.value.length;
      return _SubjectStat(e.key, e.value.length, avgSub);
    }).toList()
      ..sort((p, q) => p.avgPct.compareTo(q.avgPct));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              _statBox('${a.length}', 'Tests'),
              const SizedBox(width: 8),
              _statBox('${avg.toStringAsFixed(0)}%', 'Average'),
              const SizedBox(width: 8),
              _statBox('${best.toStringAsFixed(0)}%', 'Best'),
            ],
          ),
          if (latestId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppC.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppC.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest test: ${latestTitle.length > 44 ? '${latestTitle.substring(0, 44)}…' : latestTitle}',
                    style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _rankText ?? 'Rank / percentile dekhne ke liye button dabayein.',
                    style: TextStyle(
                      color: _rankText != null && _rankText!.startsWith('Rank') ? AppC.accent : AppC.muted,
                      fontWeight: _rankText != null && _rankText!.startsWith('Rank') ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _rankLoading ? null : () => _checkRank(latestId),
                    child: const Text('Check rank & percentile'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Last ${last.length} tests / पिछले टेस्ट',
            style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14.5),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              children: [
                for (final x in last) ...[
                  _barRow(
                    (x['mockTestTitle'] ?? 'Mock Test').toString(),
                    _pct(x),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Subject-wise (weakest first) / विषयवार',
            style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14.5),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              children: [
                for (final r in subjectRows) ...[
                  _barRow(
                    '${r.subject} · ${r.count} test${r.count > 1 ? 's' : ''}',
                    r.avgPct,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Weak subject par zyada practice karein. / कमज़ोर विषय पर ज़्यादा अभ्यास करें।',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppC.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _statBox(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: AppC.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppC.line),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 22)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: AppC.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _barRow(String label, double pct) {
    final frac = (pct / 100.0).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppC.text, fontSize: 12.5),
              ),
            ),
            const SizedBox(width: 8),
            Text('${pct.toStringAsFixed(0)}%', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 12.5)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 7,
            backgroundColor: AppC.card2,
            color: AppC.accent,
          ),
        ),
      ],
    );
  }
}

class _SubjectStat {
  final String subject;
  final int count;
  final double avgPct;
  const _SubjectStat(this.subject, this.count, this.avgPct);
}
