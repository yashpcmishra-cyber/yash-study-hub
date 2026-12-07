import 'package:flutter/material.dart';
import '../app_colors.dart';

class _Stroke {
  final Color color;
  final double width;
  final bool eraser;
  final List<Offset> points;
  _Stroke({required this.color, required this.width, required this.eraser, required this.points});
}

/// Controller taaki Mock Test / Quiz ke saare questions ke beech rough work
/// preserve rahe jab tak user khud Clear na dabaye.
class ScratchpadController extends ChangeNotifier {
  bool _open = false;
  bool _sideMode = false;
  bool _eraser = false;
  double _penWidth = 2.6;
  double _opacity = 0.45;
  int _colorIndex = 0; // 0 = adaptive blue ink, 1 = red, 2 = green, 3 = yellow
  final List<_Stroke> _strokes = <_Stroke>[];
  _Stroke? _active;

  bool get isOpen => _open;
  bool get sideMode => _sideMode;
  bool get eraser => _eraser;
  double get penWidth => _penWidth;
  double get opacity => _opacity;
  int get colorIndex => _colorIndex;
  List<_Stroke> get strokes => _strokes;

  Color get activeColor {
    switch (_colorIndex) {
      case 1:
        return const Color(0xFFE53935);
      case 2:
        return const Color(0xFF1B8A3A);
      case 3:
        return const Color(0xFFFFD400);
      default:
        return AppTheme.effectiveLight ? const Color(0xFF1D4ED8) : const Color(0xFF60A5FA);
    }
  }

  void toggle([bool? force]) {
    final next = force ?? !_open;
    if (_open == next) return;
    _open = next;
    notifyListeners();
  }

  void setColor(int idx) {
    _colorIndex = idx;
    _eraser = false;
    notifyListeners();
  }

  void setPenWidth(double w) {
    _penWidth = w;
    _eraser = false;
    notifyListeners();
  }

  void toggleEraser() {
    _eraser = !_eraser;
    notifyListeners();
  }

  void toggleSideMode() {
    _sideMode = !_sideMode;
    notifyListeners();
  }

  void setOpacity(double v) {
    _opacity = v.clamp(0.15, 0.95);
    notifyListeners();
  }

  void startStroke(Offset pt) {
    _active = _Stroke(
      color: activeColor,
      width: _eraser ? 20.0 : _penWidth,
      eraser: _eraser,
      points: <Offset>[pt],
    );
    _strokes.add(_active!);
    notifyListeners();
  }

  void addPoint(Offset pt) {
    if (_active == null) return;
    _active!.points.add(pt);
    notifyListeners();
  }

  void endStroke() {
    _active = null;
  }

  void undo() {
    if (_strokes.isEmpty) return;
    _strokes.removeLast();
    notifyListeners();
  }

  void clear() {
    if (_strokes.isEmpty) return;
    _strokes.clear();
    notifyListeners();
  }
}

class _ScratchPainter extends CustomPainter {
  final List<_Stroke> strokes;
  _ScratchPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..blendMode = s.eraser ? BlendMode.clear : BlendMode.srcOver;
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, s.width / 2, paint..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
        for (var i = 1; i < s.points.length; i++) {
          path.lineTo(s.points[i].dx, s.points[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter oldDelegate) => true;
}

/// Live Rough Sheet overlay — Scaffold ke upar Stack me place hota hai taaki
/// toolbar seedhe AppBar ke upar align ho (Question / Option A kabhi na chhipe!)
/// aur right side par "✕ Hide" hamesha pinned rahe (kabhi cut na ho!).
class ScratchpadOverlay extends StatelessWidget {
  final ScratchpadController controller;
  const ScratchpadOverlay({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.isOpen) return const SizedBox.shrink();
        final mq = MediaQuery.of(context);
        final isLand = mq.orientation == Orientation.landscape || mq.size.width >= 700;
        final bgBase = AppTheme.effectiveLight ? Colors.white : const Color(0xFF081136);
        final bgColor = bgBase.withAlpha((controller.opacity * 255).round());

        Widget sheet = Material(
          color: Colors.transparent,
          elevation: controller.sideMode ? 8 : 0,
          child: Container(
            decoration: controller.sideMode
                ? BoxDecoration(
                    border: isLand
                        ? Border(left: BorderSide(color: AppC.accent, width: 2))
                        : Border(top: BorderSide(color: AppC.accent, width: 2)),
                  )
                : null,
            child: Column(
              children: [
                _toolbar(context, isLand),
                Expanded(
                  child: Container(
                    color: bgColor,
                    child: ClipRect(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) => controller.startStroke(d.localPosition),
                        onPanUpdate: (d) => controller.addPoint(d.localPosition),
                        onPanEnd: (_) => controller.endStroke(),
                        onPanCancel: () => controller.endStroke(),
                        child: CustomPaint(
                          painter: _ScratchPainter(controller.strokes),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        if (!controller.sideMode) {
          return Positioned.fill(child: sheet);
        }
        if (isLand) {
          final w = (mq.size.width * 0.52).clamp(280.0, 560.0);
          return Positioned(top: 0, bottom: 0, right: 0, width: w, child: sheet);
        }
        return Positioned(left: 0, right: 0, bottom: 0, height: mq.size.height * 0.56, child: sheet);
      },
    );
  }

  Widget _toolbar(BuildContext context, bool isLand) {
    final primarySwatch = AppTheme.effectiveLight ? const Color(0xFF1D4ED8) : const Color(0xFF60A5FA);
    final colors = <Color>[
      primarySwatch,
      const Color(0xFFE53935),
      const Color(0xFF1B8A3A),
      const Color(0xFFFFD400),
    ];

    Widget chipBtn(String label, bool active, VoidCallback onTap, {Color? bg}) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isLand ? 7 : 8, vertical: isLand ? 4 : 5),
          decoration: BoxDecoration(
            color: bg ?? (active ? AppC.gold : Colors.white.withAlpha(36)),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: bg != null
                  ? Colors.redAccent.shade100
                  : (active ? AppC.gold : Colors.white30),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: bg != null ? Colors.white : (active ? AppC.onGold : Colors.white),
              fontSize: isLand ? 11 : 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Container(
      color: AppC.navy,
      child: SafeArea(
        bottom: false,
        left: true,
        right: true,
        top: !controller.sideMode || isLand,
        child: SizedBox(
          height: isLand ? 38 : 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < colors.length; i++)
                          GestureDetector(
                            onTap: () => controller.setColor(i),
                            child: Container(
                              width: isLand ? 20 : 22,
                              height: isLand ? 20 : 22,
                              margin: const EdgeInsets.only(right: 5),
                              decoration: BoxDecoration(
                                color: colors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: (!controller.eraser && controller.colorIndex == i) ? AppC.gold : Colors.white54,
                                  width: (!controller.eraser && controller.colorIndex == i) ? 2.4 : 1.4,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(width: 2),
                        chipBtn('Thin', !controller.eraser && controller.penWidth <= 3, () => controller.setPenWidth(2.6)),
                        const SizedBox(width: 4),
                        chipBtn('Thick', !controller.eraser && controller.penWidth > 3, () => controller.setPenWidth(6.0)),
                        const SizedBox(width: 4),
                        chipBtn('🧽 Erase', controller.eraser, controller.toggleEraser),
                        const SizedBox(width: 4),
                        chipBtn('↩ Undo', false, controller.undo),
                        const SizedBox(width: 4),
                        chipBtn('🗑 Clear', false, controller.clear),
                        const SizedBox(width: 4),
                        chipBtn(controller.sideMode ? '⬜ Full' : '◧ Side', controller.sideMode, controller.toggleSideMode),
                        const SizedBox(width: 5),
                        const Text('Bg', style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600)),
                        SizedBox(
                          width: 60,
                          height: 26,
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
                            ),
                            child: Slider(
                              value: controller.opacity,
                              min: 0.15,
                              max: 0.95,
                              activeColor: AppC.gold,
                              inactiveColor: Colors.white30,
                              onChanged: controller.setOpacity,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Pinned right: NEVER cuts off on any screen width!
                chipBtn('✕ Hide', false, () => controller.toggle(false), bg: const Color(0xFFD32F2F)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standalone Scratchpad Screen (Study Tools -> Extra Study Utilities -> Live Rough Sheet)
class ScratchpadScreen extends StatefulWidget {
  const ScratchpadScreen({super.key});

  @override
  State<ScratchpadScreen> createState() => _ScratchpadScreenState();
}

class _ScratchpadScreenState extends State<ScratchpadScreen> {
  final _ctrl = ScratchpadController();

  @override
  void initState() {
    super.initState();
    _ctrl.toggle(true);
    _ctrl.setOpacity(0.92);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppC.bg,
          appBar: AppBar(
            title: const Text('✍️ Live Rough Sheet'),
            actions: [
              IconButton(
                tooltip: 'Toggle Rough Sheet',
                icon: const Icon(Icons.draw_rounded),
                onPressed: () => _ctrl.toggle(),
              ),
            ],
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Rough Sheet Hidden',
                    style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mock Test, Paid Batch Mocks, Free MCQs aur Quiz ke upar pen icon par tap karke bhi Rough Sheet khol sakte hain.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppC.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _ctrl.toggle(true),
                    icon: const Icon(Icons.draw_rounded),
                    label: const Text('Open Rough Sheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
        ScratchpadOverlay(controller: _ctrl),
      ],
    );
  }
}
