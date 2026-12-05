import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../screens/multi_exam_tracker_screen.dart';

/// Lightweight pure-Flutter Soft Gold Shimmer sweep (no star/diamond icons,
/// respects MediaQuery.disableAnimations, 0 Firestore reads/writes).
class SoftGoldShimmer extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final bool isNav;
  final double phaseOffset; // 0.0..1.0 stagger across tiles

  const SoftGoldShimmer({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.isNav = false,
    this.phaseOffset = 0.0,
  });

  @override
  State<SoftGoldShimmer> createState() => _SoftGoldShimmerState();
}

class _SoftGoldShimmerState extends State<SoftGoldShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isNav ? 4800 : 5200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) return widget.child;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final t = (_ctrl.value + widget.phaseOffset) % 1.0;
                  // Pause 60% of cycle, then glide smoothly across the remaining 40%
                  if (t < 0.60) return const SizedBox.shrink();
                  final p = (t - 0.60) / 0.40; // 0.0 -> 1.0
                  final x = -1.4 + p * 2.8; // -1.4 -> +1.4
                  final isLight = AppTheme.effectiveLight;
                  final goldTint = widget.isNav
                      ? const Color(0x28FFD400)
                      : (isLight ? const Color(0x38FFD400) : const Color(0x24FFFF29));
                  final core = widget.isNav
                      ? const Color(0x3DFFFFFF)
                      : (isLight ? const Color(0x99FFFFFF) : const Color(0x4DFFFFFF));

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(x - 0.35, -0.6),
                        end: Alignment(x + 0.35, 0.6),
                        colors: [
                          Colors.transparent,
                          goldTint,
                          core,
                          goldTint,
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.32, 0.5, 0.68, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Homescreen Multi Exams & Dates card (reads exact same SharedPreferences key
/// 'ysh_multi_exams_v1' as MultiExamTrackerScreen — 0 Firestore reads/writes).
class HomeMultiExamsCard extends StatefulWidget {
  const HomeMultiExamsCard({super.key});

  @override
  State<HomeMultiExamsCard> createState() => _HomeMultiExamsCardState();
}

class _HomeMultiExamsCardState extends State<HomeMultiExamsCard> {
  static const String _prefKey = 'ysh_multi_exams_v1';
  List<Map<String, String>> _exams = <Map<String, String>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null || raw.isEmpty) {
        if (mounted) setState(() => _exams = <Map<String, String>>[]);
        return;
      }
      final list = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((m) => <String, String>{
                'name': (m['name'] ?? '').toString(),
                'date': (m['date'] ?? '').toString(),
              })
          .where((m) => m['name']!.isNotEmpty && m['date']!.isNotEmpty)
          .toList();
      list.sort((a, b) => a['date']!.compareTo(b['date']!));
      if (mounted) setState(() => _exams = list);
    } catch (_) {}
  }

  Future<void> _openTracker() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MultiExamTrackerScreen()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final shown = _exams.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _exams.isEmpty ? '🎯 Multi Exams & Dates' : '🎯 Multi Exams & Dates (${_exams.length})',
                  style: TextStyle(color: AppC.text, fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              InkWell(
                onTap: _openTracker,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    _exams.isEmpty ? '+ Add Exam →' : 'Manage →',
                    style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
          if (_exams.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Apne target exams aur unki dates add karein — live countdown yahin Homescreen par dikhega.',
              style: TextStyle(color: AppC.muted, fontSize: 12),
            ),
          ] else ...[
            for (final ex in shown) _examRow(ex['name']!, ex['date']!, today),
            if (_exams.length > 5) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: _openTracker,
                  child: Text(
                    'View all ${_exams.length} exams →',
                    style: TextStyle(color: AppC.accent, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _examRow(String name, String iso, DateTime today) {
    final dt = DateTime.tryParse(iso);
    String fmtDate = iso;
    String badge = '';
    Color col = AppC.accent;
    if (dt != null) {
      fmtDate = DateFormat('dd MMM yyyy').format(dt);
      final target = DateTime(dt.year, dt.month, dt.day);
      final diff = target.difference(today).inDays;
      if (diff > 0) {
        badge = '⏳ ${diff}d left';
        if (diff <= 7) col = AppC.red;
      } else if (diff == 0) {
        badge = '🔥 Today!';
        col = AppC.red;
      } else {
        badge = '✅ ${diff.abs()}d ago';
        col = AppC.muted;
      }
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppC.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppC.text, fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 2),
                Text('📅 $fmtDate', style: TextStyle(color: AppC.muted, fontSize: 11.5)),
              ],
            ),
          ),
          if (badge.isNotEmpty)
            Text(badge, style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}
