import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

class _GkItem {
  final String state;
  final String prompt;
  final String region;
  final String fact;
  const _GkItem({required this.state, this.prompt = '', required this.region, required this.fact});
}

class _StateShape {
  final String name;
  final String norm;
  final List<List<Offset>> rings; // raw lon/lat pairs
  const _StateShape(this.name, this.norm, this.rings);
}

class VisualIndiaGkScreen extends StatefulWidget {
  const VisualIndiaGkScreen({super.key});

  @override
  State<VisualIndiaGkScreen> createState() => _VisualIndiaGkScreenState();
}

class _VisualIndiaGkScreenState extends State<VisualIndiaGkScreen> {
  static List<_StateShape>? _cachedShapes;

  static const _data = <String, List<_GkItem>>{
    'states': [
      _GkItem(state: 'Rajasthan', region: 'West India', fact: 'Largest Indian state by area; Capital: Jaipur (Pink City).'),
      _GkItem(state: 'Uttar Pradesh', region: 'North India', fact: 'Most populous state; Capital: Lucknow; Dudhwa National Park.'),
      _GkItem(state: 'Madhya Pradesh', region: 'Central India', fact: 'Known as "Tiger State of India"; Capital: Bhopal.'),
      _GkItem(state: 'Maharashtra', region: 'West India', fact: 'Capital: Mumbai (Financial Capital); Ajanta & Ellora Caves.'),
      _GkItem(state: 'Gujarat', region: 'West India', fact: 'Longest coastline in India (~1,600 km); Gir National Park (Asiatic Lions).'),
      _GkItem(state: 'Assam', region: 'Northeast India', fact: 'Capital: Dispur; Kaziranga NP (One-horned Rhino) & Brahmaputra River.'),
      _GkItem(state: 'Kerala', region: 'South India', fact: 'Highest literacy rate; Capital: Thiruvananthapuram; Silent Valley NP.'),
      _GkItem(state: 'Odisha', region: 'East India', fact: 'Capital: Bhubaneswar; Chilika Lake & Konark Sun Temple.'),
      _GkItem(state: 'Tamil Nadu', region: 'South India', fact: 'Capital: Chennai; Nilgiri Biosphere Reserve & Meenakshi Temple.'),
      _GkItem(state: 'West Bengal', region: 'East India', fact: 'Capital: Kolkata; Sundarbans Mangrove Forest (Royal Bengal Tiger).'),
      _GkItem(state: 'Karnataka', region: 'South India', fact: 'Capital: Bengaluru; Jog Falls & Bandipur National Park.'),
      _GkItem(state: 'Uttarakhand', region: 'North India', fact: 'Capital: Dehradun (Winter) / Gairsain (Summer); Origin of Ganga & Yamuna.'),
    ],
    'capitals': [
      _GkItem(prompt: 'Dispur', state: 'Assam', region: 'Northeast India', fact: 'Dispur became Assam\'s capital in 1973 (earlier Shillong).'),
      _GkItem(prompt: 'Gandhinagar', state: 'Gujarat', region: 'West India', fact: 'Planned capital city on the banks of Sabarmati River.'),
      _GkItem(prompt: 'Bhubaneswar', state: 'Odisha', region: 'East India', fact: 'Known as the "Temple City of India".'),
      _GkItem(prompt: 'Raipur', state: 'Chhattisgarh', region: 'Central India', fact: 'Chhattisgarh was carved out of Madhya Pradesh on 1 Nov 2000.'),
      _GkItem(prompt: 'Ranchi', state: 'Jharkhand', region: 'East India', fact: '"City of Waterfalls"; Tropic of Cancer passes near Ranchi.'),
      _GkItem(prompt: 'Thiruvananthapuram', state: 'Kerala', region: 'South India', fact: 'Southernmost state capital of mainland India.'),
      _GkItem(prompt: 'Imphal', state: 'Manipur', region: 'Northeast India', fact: 'Near Loktak Lake — world\'s only floating National Park (Keibul Lamjao).'),
      _GkItem(prompt: 'Shimla', state: 'Himachal Pradesh', region: 'North India', fact: 'Summer capital of Himachal Pradesh (Winter: Dharamshala).'),
    ],
    'parks': [
      _GkItem(prompt: 'Kaziranga National Park', state: 'Assam', region: 'Northeast India', fact: 'UNESCO Heritage Site; home to two-thirds of world\'s One-Horned Rhinos.'),
      _GkItem(prompt: 'Jim Corbett National Park', state: 'Uttarakhand', region: 'North India', fact: 'India\'s oldest National Park (1936); Project Tiger launched here in 1973.'),
      _GkItem(prompt: 'Gir National Park', state: 'Gujarat', region: 'West India', fact: 'Only natural habitat of the Asiatic Lion in the world.'),
      _GkItem(prompt: 'Kanha National Park', state: 'Madhya Pradesh', region: 'Central India', fact: 'Famous for Barasingha (Hard-ground Swamp Deer) and Tigers.'),
      _GkItem(prompt: 'Sundarbans National Park', state: 'West Bengal', region: 'East India', fact: 'World\'s largest tidal mangrove forest in Ganga-Brahmaputra delta.'),
      _GkItem(prompt: 'Periyar National Park', state: 'Kerala', region: 'South India', fact: 'Located in Western Ghats; famous for Elephants & Tigers.'),
      _GkItem(prompt: 'Ranthambore National Park', state: 'Rajasthan', region: 'West India', fact: 'Junction of Aravalli and Vindhya hill ranges.'),
      _GkItem(prompt: 'Dudhwa National Park', state: 'Uttar Pradesh', region: 'North India', fact: 'Located in Lakhimpur Kheri district along the Nepal border.'),
    ],
    'dams': [
      _GkItem(prompt: 'Tehri Dam (Highest Dam)', state: 'Uttarakhand', region: 'North India', fact: 'Built on Bhagirathi River (~260.5 m) — highest dam in India.'),
      _GkItem(prompt: 'Hirakud Dam (Longest Earthen Dam)', state: 'Odisha', region: 'East India', fact: 'Built across Mahanadi River near Sambalpur.'),
      _GkItem(prompt: 'Bhakra Nangal Dam', state: 'Himachal Pradesh', region: 'North India', fact: 'Built on Sutlej River; reservoir is Gobind Sagar Lake.'),
      _GkItem(prompt: 'Sardar Sarovar Dam', state: 'Gujarat', region: 'West India', fact: 'Built on Narmada River; Statue of Unity stands nearby.'),
      _GkItem(prompt: 'Mettur Dam', state: 'Tamil Nadu', region: 'South India', fact: 'Built across the Kaveri River.'),
      _GkItem(prompt: 'Koyna Dam', state: 'Maharashtra', region: 'West India', fact: 'Built on Koyna River in Satara district.'),
      _GkItem(prompt: 'Idukki Arch Dam', state: 'Kerala', region: 'South India', fact: 'Asia\'s first double-curvature parabolic arch dam on Periyar River.'),
      _GkItem(prompt: 'Nagarjuna Sagar Dam', state: 'Telangana', region: 'South India', fact: 'Built across Krishna River on Telangana–Andhra Pradesh border.'),
    ],
  };

  final _rng = Random();
  String _mode = 'states';
  final Map<String, int> _idx = {'states': 0, 'capitals': 0, 'parks': 0, 'dams': 0};
  late _GkItem _cur;
  List<String> _opts = const [];
  String? _picked;
  int _ok = 0;
  int _tot = 0;
  int _streak = 0;
  bool _loadingMap = true;
  List<_StateShape>? _shapes;
  final Map<String, List<Path>> _hitPaths = <String, List<Path>>{};
  String _tappedTip = '';

  static String _norm(String raw) {
    final s = raw.trim().toLowerCase().replaceAll('&', 'and').replaceAll(RegExp(r'\s+'), ' ');
    const aliases = <String, String>{
      'orissa': 'odisha',
      'uttaranchal': 'uttarakhand',
      'nct of delhi': 'delhi',
      'arunanchal pradesh': 'arunachal pradesh',
      'pondicherry': 'puducherry',
      'andaman and nicobar': 'andaman and nicobar islands',
    };
    return aliases[s] ?? s;
  }

  @override
  void initState() {
    super.initState();
    _next(resetState: false);
    _loadGeoJson();
  }

  Future<void> _loadGeoJson() async {
    if (_cachedShapes != null) {
      if (mounted) setState(() { _shapes = _cachedShapes; _loadingMap = false; });
      return;
    }
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 7);
      final req = await client.getUrl(Uri.parse('https://cdn.jsdelivr.net/gh/india-in-data/india-states-2019@master/india_states.geojson'));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final body = await res.transform(utf8.decoder).join();
      final map = jsonDecode(body) as Map<String, dynamic>;
      final feats = (map['features'] as List).cast<Map<String, dynamic>>();
      final shapes = <_StateShape>[];
      for (final f in feats) {
        final props = (f['properties'] as Map?) ?? const {};
        final name = (props['st_nm'] ?? props['ST_NM'] ?? props['NAME_1'] ?? props['name'] ?? props['state'] ?? '').toString();
        if (name.isEmpty) continue;
        final geom = f['geometry'] as Map?;
        if (geom == null) continue;
        final type = geom['type'];
        final coords = geom['coordinates'] as List?;
        if (coords == null) continue;
        final rings = <List<Offset>>[];
        void addRing(List r) {
          final pts = <Offset>[];
          // Downsample dense rings slightly for 60fps mobile painting
          final step = r.length > 260 ? 2 : 1;
          for (var i = 0; i < r.length; i += step) {
            final c = r[i] as List;
            pts.add(Offset((c[0] as num).toDouble(), (c[1] as num).toDouble()));
          }
          if (pts.length >= 3) rings.add(pts);
        }
        if (type == 'Polygon') {
          for (final ring in coords) {
            addRing(ring as List);
          }
        } else if (type == 'MultiPolygon') {
          for (final poly in coords) {
            for (final ring in (poly as List)) {
              addRing(ring as List);
            }
          }
        }
        if (rings.isNotEmpty) shapes.add(_StateShape(name, _norm(name), rings));
      }
      client.close();
      if (shapes.isNotEmpty) {
        _cachedShapes = shapes;
        if (mounted) setState(() { _shapes = shapes; _loadingMap = false; });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingMap = false);
  }

  void _next({String? mode, bool resetState = true}) {
    final m = mode ?? _mode;
    final list = _data[m]!;
    final i = _idx[m] ?? 0;
    final item = list[i % list.length];
    _idx[m] = i + 1;

    final all = _data.values.expand((l) => l.map((x) => x.state)).toSet().toList();
    final dist = all.where((s) => _norm(s) != _norm(item.state)).toList()..shuffle(_rng);
    final opts = [item.state, ...dist.take(3)]..shuffle(_rng);

    if (resetState) {
      setState(() {
        _mode = m;
        _cur = item;
        _opts = opts;
        _picked = null;
        _tappedTip = '';
      });
    } else {
      _mode = m;
      _cur = item;
      _opts = opts;
    }
  }

  void _pick(String chosen) {
    if (_picked != null) return;
    final right = _norm(chosen) == _norm(_cur.state);
    setState(() {
      _picked = chosen;
      _tappedTip = chosen;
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
    final wide = MediaQuery.of(context).size.width >= 760;
    return Scaffold(
      backgroundColor: AppC.bg,
      appBar: AppBar(title: const Text('🗺️ Visual India GK Quiz')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _stat('Score: $_ok/$_tot'),
              _stat('Streak: $_streak 🔥'),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _mChip('States', 'states'),
              _mChip('Capitals', 'capitals'),
              _mChip('National Parks', 'parks'),
              _mChip('Major Dams', 'dams'),
            ],
          ),
          const SizedBox(height: 12),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: _mapCard()),
                const SizedBox(width: 12),
                Expanded(flex: 9, child: _quizCard()),
              ],
            )
          else ...[
            _mapCard(),
            const SizedBox(height: 12),
            _quizCard(),
          ],
        ],
      ),
    );
  }

  Widget _stat(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppC.line)),
        child: Text(t, style: TextStyle(color: AppC.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );

  Widget _mChip(String label, String key) {
    final on = _mode == key;
    return ChoiceChip(
      label: Text(label),
      selected: on,
      selectedColor: AppC.navy,
      labelStyle: TextStyle(color: on ? Colors.white : AppC.text, fontWeight: FontWeight.w700),
      onSelected: (_) => _next(mode: key),
    );
  }

  Widget _mapCard() {
    if (_loadingMap) {
      return Container(
        height: 300,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 10),
            Text('Loading interactive India map…', style: TextStyle(color: AppC.muted, fontSize: 13)),
          ],
        ),
      );
    }

    if (_shapes == null || _shapes!.isEmpty) {
      // Offline graceful interactive state grid
      final all = _data.values.expand((l) => l.map((x) => x.state)).toSet().toList()..sort();
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Offline State Picker — Tap a State:', style: TextStyle(color: AppC.muted, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: all.map((st) {
                final isOk = _picked != null && _norm(st) == _norm(_cur.state);
                final isNo = _picked != null && _norm(st) == _norm(_picked!) && !isOk;
                return InkWell(
                  onTap: _picked != null ? null : () => _pick(st),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isOk ? AppC.green : (isNo ? AppC.red : AppC.card),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppC.line),
                    ),
                    child: Text(st, style: TextStyle(color: (isOk || isNo) ? Colors.white : AppC.text, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: AppC.tile, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
      child: Column(
        children: [
          if (_tappedTip.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(color: AppC.navy, borderRadius: BorderRadius.circular(8)),
              child: Text(_tappedTip, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          AspectRatio(
            aspectRatio: 0.92,
            child: GestureDetector(
              onTapUp: (d) {
                if (_picked != null) return;
                for (final entry in _hitPaths.entries) {
                  for (final path in entry.value) {
                    if (path.contains(d.localPosition)) {
                      _pick(entry.key);
                      return;
                    }
                  }
                }
              },
              child: CustomPaint(
                painter: _IndiaMapPainter(
                  shapes: _shapes!,
                  hitPaths: _hitPaths,
                  answered: _picked != null,
                  correctNorm: _norm(_cur.state),
                  pickedNorm: _picked == null ? '' : _norm(_picked!),
                  isLight: AppTheme.effectiveLight,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quizCard() {
    String badge = 'STATES MAP QUIZ';
    String prompt = 'Tap on ${_cur.state} on the India map:';
    if (_mode == 'capitals') {
      badge = 'CAPITALS QUIZ';
      prompt = 'Which state has ${_cur.prompt} as its capital?';
    } else if (_mode == 'parks') {
      badge = 'NATIONAL PARKS QUIZ';
      prompt = 'Where is ${_cur.prompt} located?';
    } else if (_mode == 'dams') {
      badge = 'MAJOR DAMS & RIVERS';
      prompt = 'In which state is ${_cur.prompt} situated?';
    }
    const keys = ['A', 'B', 'C', 'D'];
    final right = _picked != null && _norm(_picked!) == _norm(_cur.state);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: AppC.navy, borderRadius: BorderRadius.circular(6)),
            child: Text(badge, style: TextStyle(color: AppC.gold, fontSize: 10.5, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          Text(prompt, style: TextStyle(color: AppC.text, fontSize: 16, fontWeight: FontWeight.w700, height: 1.45)),
          const SizedBox(height: 6),
          Text('💡 Map par direct state tap karo ya neeche 4 options me se chuno:', style: TextStyle(color: AppC.muted, fontSize: 12)),
          const SizedBox(height: 10),
          for (var i = 0; i < _opts.length; i++) _optTile(keys[i], _opts[i]),
          if (_picked != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppC.goldWash,
                borderRadius: BorderRadius.circular(10),
                border: Border(left: BorderSide(color: AppC.amber, width: 4)),
              ),
              child: Text(
                right ? '✅ Correct! — ${_cur.fact}' : '❌ Correct: ${_cur.state} — ${_cur.fact}',
                style: TextStyle(color: AppC.text, fontSize: 12.5, height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton(
                onPressed: _picked != null
                    ? null
                    : () {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text('Hint: Located in ${_cur.region}'), duration: const Duration(seconds: 2)));
                      },
                child: const Text('🔍 Hint'),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () => _next(),
                style: ElevatedButton.styleFrom(backgroundColor: AppC.gold, foregroundColor: AppC.onGold),
                child: const Text('Next Question →', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _optTile(String key, String st) {
    final answered = _picked != null;
    final isRight = answered && _norm(st) == _norm(_cur.state);
    final isWrong = answered && _norm(st) == _norm(_picked!) && !isRight;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: answered ? null : () => _pick(st),
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                decoration: BoxDecoration(color: isRight ? AppC.green : (isWrong ? AppC.red : AppC.card2), borderRadius: BorderRadius.circular(7)),
                child: Text(key, style: TextStyle(color: (isRight || isWrong) ? Colors.white : AppC.text, fontSize: 12, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(st, style: TextStyle(color: AppC.text, fontSize: 13.5, fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndiaMapPainter extends CustomPainter {
  final List<_StateShape> shapes;
  final Map<String, List<Path>> hitPaths;
  final bool answered;
  final String correctNorm;
  final String pickedNorm;
  final bool isLight;

  _IndiaMapPainter({
    required this.shapes,
    required this.hitPaths,
    required this.answered,
    required this.correctNorm,
    required this.pickedNorm,
    required this.isLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Bounding box of India lon [68.1, 97.4], lat [6.7, 37.1]
    const minLon = 67.8, maxLon = 97.8, minLat = 6.5, maxLat = 37.4;
    const pad = 10.0;
    final availW = size.width - pad * 2;
    final availH = size.height - pad * 2;
    final scaleX = availW / (maxLon - minLon);
    final scaleY = availH / (maxLat - minLat);
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final offX = (size.width - (maxLon - minLon) * scale) / 2;
    final offY = (size.height - (maxLat - minLat) * scale) / 2;

    Offset project(Offset ll) => Offset(
          offX + (ll.dx - minLon) * scale,
          offY + (maxLat - ll.dy) * scale,
        );

    hitPaths.clear();
    final strokePaint = Paint()
      ..color = isLight ? Colors.white : const Color(0xFF050B24)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;

    for (final st in shapes) {
      Color fill = isLight ? const Color(0xFFD8E0FF) : const Color(0xFF1A2D70);
      if (answered && st.norm == correctNorm) {
        fill = const Color(0xFF1B8A3A);
      } else if (answered && st.norm == pickedNorm) {
        fill = const Color(0xFFD32F2F);
      }
      final fillPaint = Paint()
        ..color = fill
        ..style = PaintingStyle.fill;

      final paths = <Path>[];
      for (final ring in st.rings) {
        final p = Path();
        final first = project(ring.first);
        p.moveTo(first.dx, first.dy);
        for (var i = 1; i < ring.length; i++) {
          final pt = project(ring[i]);
          p.lineTo(pt.dx, pt.dy);
        }
        p.close();
        canvas.drawPath(p, fillPaint);
        canvas.drawPath(p, strokePaint);
        paths.add(p);
      }
      hitPaths[st.name] = paths;
    }
  }

  @override
  bool shouldRepaint(covariant _IndiaMapPainter old) =>
      old.answered != answered || old.correctNorm != correctNorm || old.pickedNorm != pickedNorm || old.isLight != isLight;
}
