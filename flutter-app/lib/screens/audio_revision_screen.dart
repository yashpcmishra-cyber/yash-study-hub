import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../data/ahc_pyq_data.dart';
import '../data/daily_gyan_data.dart';
import '../services/notes_store.dart';
import '../services/tts_service.dart';
import 'english_drill_screen.dart';

class _AudioItem {
  final String title;
  final String sub;
  final String speech;
  const _AudioItem(this.title, this.sub, this.speech);
}

/// Hands-Free Audio Revision Mode (native Android TextToSpeech, 0 Firestore calls).
class AudioRevisionScreen extends StatefulWidget {
  const AudioRevisionScreen({super.key});

  @override
  State<AudioRevisionScreen> createState() => _AudioRevisionScreenState();
}

class _AudioRevisionScreenState extends State<AudioRevisionScreen> {
  int _src = 0; // 0 = Recent Words, 1 = Phrasal Verbs, 2 = My Notes
  int _idx = 0;
  double _rate = 0.95;
  bool _playing = false;
  List<_AudioItem> _items = <_AudioItem>[];

  @override
  void initState() {
    super.initState();
    _buildList();
  }

  @override
  void dispose() {
    TtsService.stop();
    super.dispose();
  }

  Future<void> _buildList() async {
    final list = <_AudioItem>[];
    if (_src == 0) {
      final pool = <GyanWord>[...kAhcPyqWords.reversed.take(10), ...kGyanWords.take(5)];
      for (final w in pool.take(12)) {
        final syn = w.syn.isNotEmpty ? 'Synonyms: ${w.syn.join(', ')}. ' : '';
        list.add(_AudioItem(w.word, w.hi, '${w.word}. ${w.en}. ${syn}Example: ${w.example}'));
      }
    } else if (_src == 1) {
      for (final p in EnglishDrillScreen.phrasalVerbs) {
        list.add(_AudioItem(p[0], p[1], '${p[0]}. Means ${p[1].split('/').first.trim()}. Example: ${p[2]}'));
      }
    } else {
      final notes = await NotesStore.all();
      if (notes.isEmpty) {
        list.add(const _AudioItem('No Saved Notes', 'Pehle My Notes mein note save karein', 'You have no saved notes yet.'));
      } else {
        for (final n in notes.take(25)) {
          list.add(_AudioItem(
            n.title.isEmpty ? 'Saved Note' : n.title,
            n.body.length > 70 ? '${n.body.substring(0, 70)}…' : n.body,
            '${n.title}. ${n.body}',
          ));
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _items = list;
      _idx = 0;
      _playing = false;
    });
  }

  Future<void> _speakCurrent() async {
    if (_items.isEmpty) return;
    final cur = _items[_idx];
    setState(() => _playing = true);
    final ok = await TtsService.speak(cur.speech, rate: _rate);
    if (!ok && mounted) {
      setState(() => _playing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Android TTS is device par available nahi hai.')),
      );
    }
  }

  Future<void> _stop() async {
    await TtsService.stop();
    if (mounted) setState(() => _playing = false);
  }

  void _step(int d) {
    if (_items.isEmpty) return;
    setState(() => _idx = (_idx + d) % _items.length);
    if (_playing) _speakCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final cur = _items.isEmpty ? null : _items[_idx];
    return Scaffold(
      appBar: AppBar(title: const Text('🔊 Hands-Free Audio Revision')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(label: const Text('📖 Latest Words'), selected: _src == 0, onSelected: (_) { _stop(); _src = 0; _buildList(); }),
              ChoiceChip(label: const Text('🔗 Phrasal Verbs'), selected: _src == 1, onSelected: (_) { _stop(); _src = 1; _buildList(); }),
              ChoiceChip(label: const Text('📝 My Notes'), selected: _src == 2, onSelected: (_) { _stop(); _src = 2; _buildList(); }),
            ],
          ),
          const SizedBox(height: 14),
          if (cur != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppC.line)),
              child: Column(
                children: [
                  Text('${_idx + 1} / ${_items.length}', style: TextStyle(color: AppC.muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Text(cur.title, textAlign: TextAlign.center, style: TextStyle(color: AppC.accent, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(cur.sub, textAlign: TextAlign.center, style: TextStyle(color: AppC.text, fontSize: 13.5)),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(12)),
                    child: Text(cur.speech, textAlign: TextAlign.center, style: TextStyle(color: AppC.text70, fontSize: 13, height: 1.4)),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(onPressed: () => _step(-1), child: const Text('⏮ Prev')),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _playing ? _stop : _speakCurrent,
                        child: Text(_playing ? '⏹ Stop' : '▶️ Play Audio'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(onPressed: () => _step(1), child: const Text('Next ⏭')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: const [0.8, 0.95, 1.15].map((r) => r).map((r) {
                      return ChoiceChip(
                        label: Text('${r == 0.95 ? '1.0' : r}x'),
                        selected: _rate == r,
                        onSelected: (_) {
                          setState(() => _rate = r);
                          if (_playing) _speakCurrent();
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
