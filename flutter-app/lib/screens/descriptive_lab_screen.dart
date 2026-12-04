import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';

class DescriptiveLabScreen extends StatefulWidget {
  const DescriptiveLabScreen({super.key});

  @override
  State<DescriptiveLabScreen> createState() => _DescriptiveLabScreenState();
}

class _DescriptiveLabScreenState extends State<DescriptiveLabScreen> {
  static const _kDrafts = 'ysh_desc_drafts_v1';
  static const _topics = <String, List<String>>{
    'essay': [
      'Digital Rupee (e₹) & UPI: Transforming India into a Cashless Economy',
      'Role of Artificial Intelligence in Indian Banking & Risk Management',
      'Financial Inclusion in Rural India: Progress and Remaining Challenges',
      'Climate Change and Sustainable Agriculture in India',
    ],
    'letter': [
      'Letter to Bank Manager reporting an unauthorized UPI debit transaction',
      'Letter to the Editor regarding rising online job & OTP cyber scams',
      'Letter to Municipal Commissioner about monsoon waterlogging in your locality',
      'Letter to Branch Manager requesting educational loan sanction for higher studies',
    ],
  };

  final _ctrl = TextEditingController();
  Timer? _timer;
  String _type = 'essay';
  int _topicIdx = 0;
  int _sec = 1800;
  bool _running = false;
  bool _showGuide = false;
  List<Map<String, dynamic>> _drafts = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadDrafts() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kDrafts);
      if (raw != null) {
        final decoded = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
        if (mounted) setState(() => _drafts = decoded);
      }
    } catch (_) {}
  }

  Future<void> _persistDrafts() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kDrafts, jsonEncode(_drafts));
    } catch (_) {}
  }

  int get _target => _type == 'essay' ? 250 : 150;
  int get _words {
    final t = _ctrl.text.trim();
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  String get _fmtTime {
    final m = (_sec ~/ 60).toString().padLeft(2, '0');
    final s = (_sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_sec > 0) {
        setState(() => _sec--);
      } else {
        t.cancel();
        setState(() => _running = false);
        _snack('30-minute Descriptive timer finished!');
      }
    });
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _sec = 1800;
    });
  }

  Future<void> _saveDraft() async {
    final txt = _ctrl.text.trim();
    if (txt.isEmpty) {
      _snack('Pehle kuch likhein!');
      return;
    }
    final now = TimeOfDay.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final entry = <String, dynamic>{
      'type': _type,
      'topic': _topics[_type]![_topicIdx],
      'text': txt,
      'words': _words,
      'at': '$hh:$mm',
    };
    setState(() {
      _drafts = [entry, ..._drafts].take(12).toList();
    });
    await _persistDrafts();
    _snack('Draft saved locally (0 Firestore writes!)');
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 820;
    return Scaffold(
      backgroundColor: AppC.bg,
      appBar: AppBar(title: const Text('📄 Descriptive Writing Lab')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line)),
                child: Text('⏱ $_fmtTime', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              ElevatedButton(
                onPressed: _toggleTimer,
                style: ElevatedButton.styleFrom(backgroundColor: AppC.gold, foregroundColor: AppC.onGold),
                child: Text(_running ? '⏸ Pause' : '▶ Start', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              OutlinedButton(onPressed: _resetTimer, child: const Text('↺ Reset')),
            ],
          ),
          const SizedBox(height: 12),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 13, child: _editorCard()),
                const SizedBox(width: 12),
                Expanded(flex: 7, child: _draftsCard()),
              ],
            )
          else ...[
            _editorCard(),
            const SizedBox(height: 12),
            _draftsCard(),
          ],
        ],
      ),
    );
  }

  Widget _editorCard() {
    final list = _topics[_type]!;
    final w = _words;
    final minOk = (_target * 0.9).round();
    final maxOk = (_target * 1.1).round();
    Color mColor = AppC.accent;
    String status = 'Start typing...';
    if (w > 0 && w < minOk) {
      status = '${minOk - w} more words to safe zone';
    } else if (w >= minOk && w <= maxOk) {
      mColor = AppC.green;
      status = '✅ Ideal Exam Word Limit!';
    } else if (w > maxOk) {
      mColor = AppC.red;
      status = '⚠️ ${w - maxOk} words over limit';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Essay (250w)'),
                selected: _type == 'essay',
                selectedColor: AppC.navy,
                labelStyle: TextStyle(color: _type == 'essay' ? Colors.white : AppC.text, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() {
                  _type = 'essay';
                  _topicIdx = 0;
                }),
              ),
              ChoiceChip(
                label: const Text('Formal Letter (150w)'),
                selected: _type == 'letter',
                selectedColor: AppC.navy,
                labelStyle: TextStyle(color: _type == 'letter' ? Colors.white : AppC.text, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() {
                  _type = 'letter';
                  _topicIdx = 0;
                }),
              ),
              OutlinedButton(
                onPressed: () => setState(() => _showGuide = !_showGuide),
                child: const Text('💡 Format'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: _topicIdx,
            isExpanded: true,
            dropdownColor: AppC.card,
            style: TextStyle(color: AppC.text, fontSize: 13.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: AppC.tile,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppC.line)),
            ),
            items: [
              for (var i = 0; i < list.length; i++)
                DropdownMenuItem(value: i, child: Text(list[i], maxLines: 2, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _topicIdx = v);
            },
          ),
          if (_showGuide) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppC.goldWash,
                borderRadius: BorderRadius.circular(10),
                border: Border(left: BorderSide(color: AppC.amber, width: 4)),
              ),
              child: Text(
                _type == 'essay'
                    ? 'Essay Blueprint (250w): 1) Intro (40–50w): Hook + context. 2) Body (140–150w): Facts, pros/cons, RBI/Govt steps. 3) Conclusion (40–50w): Balanced way forward.'
                    : 'Formal Letter Blueprint (150w): Sender Address → Date → Receiver Designation & Address → Subject Line → Salutation → Crisp 3-paragraph Body → Thanking you, Yours faithfully.',
                style: TextStyle(color: AppC.text, fontSize: 12.5, height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            maxLines: 10,
            minLines: 8,
            style: TextStyle(color: AppC.text, fontSize: 14, height: 1.6),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Start typing your Essay or Formal Letter here...',
              hintStyle: TextStyle(color: AppC.muted),
              filled: true,
              fillColor: AppC.tile,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide(color: AppC.line)),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('Words: $w / $_target', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w800, fontSize: 13)),
              const Spacer(),
              Flexible(
                child: Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: mColor, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (w / _target).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppC.card2,
              color: mColor,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: _saveDraft,
                style: ElevatedButton.styleFrom(backgroundColor: AppC.gold, foregroundColor: AppC.onGold),
                icon: const Icon(Icons.save_rounded, size: 18),
                label: const Text('Save Draft', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final txt = _ctrl.text.trim();
                  if (txt.isEmpty) {
                    _snack('Editor khali hai');
                    return;
                  }
                  Share.share('Topic: ${list[_topicIdx]}\n\n$txt');
                },
                icon: const Icon(Icons.share_rounded, size: 17),
                label: const Text('Share'),
              ),
              OutlinedButton(
                onPressed: () {
                  _ctrl.clear();
                  setState(() {});
                },
                style: OutlinedButton.styleFrom(foregroundColor: AppC.red),
                child: const Text('Clear'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _draftsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🗂 Saved Drafts (Local Device)', style: TextStyle(color: AppC.text, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 10),
          if (_drafts.isEmpty)
            Text('Abhi koi saved draft nahi hai. Likhein aur Save Draft dabayein.', style: TextStyle(color: AppC.muted, fontSize: 12.5))
          else
            for (var i = 0; i < _drafts.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${(_drafts[i]['type'] ?? 'essay').toString().toUpperCase()}: ${_drafts[i]['topic'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text('${_drafts[i]['words'] ?? 0} words • ${_drafts[i]['at'] ?? ''}', style: TextStyle(color: AppC.muted, fontSize: 11)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            final d = _drafts[i];
                            final tp = (d['type'] == 'letter') ? 'letter' : 'essay';
                            final idx = _topics[tp]!.indexOf((d['topic'] ?? '').toString());
                            setState(() {
                              _type = tp;
                              _topicIdx = idx >= 0 ? idx : 0;
                              _ctrl.text = (d['text'] ?? '').toString();
                            });
                            _snack('Draft loaded');
                          },
                          child: const Text('Load'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: AppC.red),
                          onPressed: () async {
                            setState(() => _drafts.removeAt(i));
                            await _persistDrafts();
                            _snack('Draft deleted');
                          },
                          child: const Text('Delete'),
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
}
