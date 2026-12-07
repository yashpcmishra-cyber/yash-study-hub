import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../app_colors.dart';
import 'soft_gold_shimmer.dart';

Color _ha(Color c, double op) =>
    c.withAlpha((op.clamp(0.0, 1.0) * 255).round());

enum _TileCat { blue, gold, teal, violet }

class _CatStyle {
  final List<Color> tileBg;
  final Color border;
  final Color bevel;
  final Color shadow;
  final List<Color> sqBg;
  final Color sqBorder;
  final Color sqShadow;

  const _CatStyle({
    required this.tileBg,
    required this.border,
    required this.bevel,
    required this.shadow,
    required this.sqBg,
    required this.sqBorder,
    required this.sqShadow,
  });
}

/// 3D Tactile Clay/Plush Home Tile with:
/// - Custom 3D Glossy Layered Vector Icons (15 bespoke CustomPainter icons, 0 extra packages)
/// - 4 Smart Category Colour Families (Light + Dark adaptive)
/// - Moving Gold Sheen on Paid Batches, Rocket Float on Smart Study, Bolt Glint on Pocket Formulas
/// - Radar Pulse Red Dot when unread/due
/// - One-time Staggered Entrance Wave per app session
class Home3dTile extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool dot;
  final int index;

  const Home3dTile({
    super.key,
    required this.label,
    required this.onTap,
    this.dot = false,
    this.index = 0,
  });

  @override
  State<Home3dTile> createState() => _Home3dTileState();
}

class _Home3dTileState extends State<Home3dTile>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static bool _sessionWaved = false;

  bool _pressed = false;
  late final bool _doWave;
  AnimationController? _waveCtrl;
  AnimationController? _fxCtrl;

  bool get _isPaidBatches => widget.label == 'Paid Batches';
  bool get _needsFx => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _doWave = !_sessionWaved;
    if (_doWave) {
      _waveCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 440),
      );
      final delayMs = (widget.index * 26).clamp(0, 420);
      Future<void>.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _waveCtrl?.forward();
      });
      if (widget.index >= 14) {
        Future<void>.delayed(const Duration(milliseconds: 520), () {
          _sessionWaved = true;
        });
      }
    }
    if (_needsFx) {
      _fxCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3600),
      );
    }
  }

  @override
  void didUpdateWidget(covariant Home3dTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_needsFx && _fxCtrl == null) {
      _fxCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3600),
      );
      final reduce = MediaQuery.disableAnimationsOf(context);
      if (!reduce) _fxCtrl!.repeat();
    } else if (!_needsFx && _fxCtrl != null) {
      _fxCtrl!.dispose();
      _fxCtrl = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_fxCtrl != null) {
      if (reduce) {
        if (_fxCtrl!.isAnimating) _fxCtrl!.stop();
      } else if (!_fxCtrl!.isAnimating) {
        _fxCtrl!.repeat();
      }
    }
    if (reduce && _waveCtrl != null && _waveCtrl!.value < 1.0) {
      _waveCtrl!.value = 1.0;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_fxCtrl == null) return;
    if (state == AppLifecycleState.resumed) {
      final reduce = mounted && MediaQuery.disableAnimationsOf(context);
      if (!reduce && !_fxCtrl!.isAnimating) _fxCtrl!.repeat();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_fxCtrl!.isAnimating) _fxCtrl!.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _waveCtrl?.dispose();
    _fxCtrl?.dispose();
    super.dispose();
  }

  static _TileCat _catFor(String label) {
    switch (label) {
      case 'Mock Tests':
      case 'Free MCQs':
      case 'Daily Quiz':
        return _TileCat.blue;
      case 'PDF Library':
      case 'Paid Batches':
      case 'My Course':
        return _TileCat.gold;
      case 'Smart Revision':
      case 'Progress':
      case 'Mistake Book':
        return _TileCat.teal;
      default:
        return _TileCat.violet;
    }
  }

  static _CatStyle _styleFor(_TileCat cat, bool light) {
    switch (cat) {
      case _TileCat.blue:
        return light
            ? _CatStyle(
                tileBg: const [Colors.white, Color(0xFFFAFBFD)],
                border: _ha(const Color(0xFF3B82F6), 0.36),
                bevel: const Color(0xFF93C5FD),
                shadow: _ha(const Color(0xFF2563EB), 0.14),
                sqBg: const [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
                sqBorder: _ha(const Color(0xFF3B82F6), 0.28),
                sqShadow: _ha(const Color(0xFF2563EB), 0.18),
              )
            : _CatStyle(
                tileBg: const [Color(0xFF131F42), Color(0xFF0C142E)],
                border: _ha(const Color(0xFF60A5FA), 0.78),
                bevel: const Color(0xFF2563EB),
                shadow: _ha(const Color(0xFF3B82F6), 0.24),
                sqBg: const [Color(0xFFF0F9FF), Color(0xFFBAE6FD)],
                sqBorder: Colors.white,
                sqShadow: _ha(const Color(0xFF38BDF8), 0.38),
              );
      case _TileCat.gold:
        return light
            ? _CatStyle(
                tileBg: const [Colors.white, Color(0xFFFAFBFD)],
                border: _ha(const Color(0xFFF59E0B), 0.48),
                bevel: const Color(0xFFFCD34D),
                shadow: _ha(const Color(0xFFD97706), 0.16),
                sqBg: const [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                sqBorder: _ha(const Color(0xFFF59E0B), 0.36),
                sqShadow: _ha(const Color(0xFFD97706), 0.20),
              )
            : _CatStyle(
                tileBg: const [Color(0xFF241E12), Color(0xFF14110A)],
                border: _ha(const Color(0xFFFFD400), 0.82),
                bevel: const Color(0xFFD97706),
                shadow: _ha(const Color(0xFFFACC15), 0.26),
                sqBg: const [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
                sqBorder: Colors.white,
                sqShadow: _ha(const Color(0xFFFACC15), 0.42),
              );
      case _TileCat.teal:
        return light
            ? _CatStyle(
                tileBg: const [Colors.white, Color(0xFFFAFBFD)],
                border: _ha(const Color(0xFF10B981), 0.38),
                bevel: const Color(0xFF6EE7B7),
                shadow: _ha(const Color(0xFF059669), 0.14),
                sqBg: const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                sqBorder: _ha(const Color(0xFF10B981), 0.30),
                sqShadow: _ha(const Color(0xFF059669), 0.18),
              )
            : _CatStyle(
                tileBg: const [Color(0xFF0E2623), Color(0xFF081716)],
                border: _ha(const Color(0xFF34D399), 0.78),
                bevel: const Color(0xFF059669),
                shadow: _ha(const Color(0xFF10B981), 0.24),
                sqBg: const [Color(0xFFECFDF5), Color(0xFFA7F3D0)],
                sqBorder: Colors.white,
                sqShadow: _ha(const Color(0xFF34D399), 0.36),
              );
      case _TileCat.violet:
        return light
            ? _CatStyle(
                tileBg: const [Colors.white, Color(0xFFFAFBFD)],
                border: _ha(const Color(0xFF8B5CF6), 0.34),
                bevel: const Color(0xFFC4B5FD),
                shadow: _ha(const Color(0xFF7C3AED), 0.13),
                sqBg: const [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
                sqBorder: _ha(const Color(0xFF8B5CF6), 0.28),
                sqShadow: _ha(const Color(0xFF7C3AED), 0.18),
              )
            : _CatStyle(
                tileBg: const [Color(0xFF20163D), Color(0xFF120D26)],
                border: _ha(const Color(0xFFC4B5FD), 0.78),
                bevel: const Color(0xFF7C3AED),
                shadow: _ha(const Color(0xFFA78BFA), 0.26),
                sqBg: const [Color(0xFFFAF5FF), Color(0xFFDDD6FE)],
                sqBorder: Colors.white,
                sqShadow: _ha(const Color(0xFFA78BFA), 0.38),
              );
    }
  }

  @override
  Widget build(BuildContext context) {
    final light = AppTheme.effectiveLight;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final cat = _catFor(widget.label);
    final st = _styleFor(cat, light);
    final phase = ((widget.label.hashCode.abs() % 10) / 10.0);

    Widget iconWidget = CustomPaint(
      size: const Size(26, 26),
      painter: _TileIconPainter(widget.label),
    );



    final squircle = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: st.sqBg,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: st.sqBorder, width: 1.15),
        boxShadow: [
          BoxShadow(
            color: st.sqShadow,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Top specular glass highlight inside squircle
          Positioned(
            top: 2,
            left: 5,
            right: 5,
            height: 16,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                    bottom: Radius.elliptical(20, 8),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _ha(Colors.white, light ? 0.68 : 0.55),
                      _ha(Colors.white, 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          iconWidget,
        ],
      ),
    );

    final Widget animatedSquircle = (!reduce && _fxCtrl != null)
        ? AnimatedBuilder(
            animation: _fxCtrl!,
            builder: (_, child) {
              // Staggered 3.6s slow heartbeat wave across all 15 tiles
              final p = (_fxCtrl!.value + widget.index * 0.067) % 1.0;
              double sc = 1.0;
              double dy = 0.0;
              if (p < 0.24) {
                final k = math.sin((p / 0.24) * math.pi * 0.5);
                sc = 1.0 + 0.09 * k;
                dy = -2.4 * k;
              } else if (p < 0.40) {
                final k = (p - 0.24) / 0.16;
                sc = 1.09 - 0.08 * k;
                dy = -2.4 + 2.0 * k;
              } else if (p < 0.56) {
                final k = math.sin(((p - 0.40) / 0.16) * math.pi * 0.5);
                sc = 1.01 + 0.05 * k;
                dy = -0.4 - 1.2 * k;
              } else if (p < 0.78) {
                final k = (p - 0.56) / 0.22;
                sc = 1.06 - 0.06 * k;
                dy = -1.6 + 1.6 * k;
              }
              return Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(scale: sc, child: child),
              );
            },
            child: squircle,
          )
        : squircle;

    final tileBody = AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(0, _pressed ? 2.8 : 0, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: st.tileBg,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: st.border, width: 1.45),
        boxShadow: [
          // 3D Clay/Plush Bottom Bevel
          BoxShadow(
            color: st.bevel,
            blurRadius: 0,
            offset: Offset(0, _pressed ? 1.0 : 3.8),
          ),
          // Soft Ambient Elevation Shadow
          BoxShadow(
            color: st.shadow,
            blurRadius: _pressed ? 5 : 14,
            offset: Offset(0, _pressed ? 2 : 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15.5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Moving Gold Sheen on Paid Batches
            if (_isPaidBatches && !reduce && _fxCtrl != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _fxCtrl!,
                    builder: (_, __) {
                      final t = _fxCtrl!.value;
                      if (t < 0.52) return const SizedBox.shrink();
                      final p = (t - 0.52) / 0.48;
                      final alignX = -2.2 + p * 4.4;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(alignX - 0.65, -0.8),
                            end: Alignment(alignX + 0.65, 0.8),
                            colors: [
                              Colors.transparent,
                              _ha(const Color(0xFFFFD700), 0.34),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            // Icon + Label (overflow-proof on compact 72px phones & large system font sizes)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      animatedSquircle,
                      const SizedBox(height: 4),
                      Text(
                        widget.label,
                        maxLines: 1,
                        style: TextStyle(
                          color: AppC.text,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Radar Pulse Red Dot (when unread/due)
            if (widget.dot)
              Positioned(
                top: 7,
                right: 7,
                child: _buildRadarDot(reduce, light),
              ),
          ],
        ),
      ),
    );

    Widget result = GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: SoftGoldShimmer(
        borderRadius: 17,
        phaseOffset: phase,
        child: tileBody,
      ),
    );

    // One-time Staggered Entrance Wave
    if (_doWave && _waveCtrl != null && !reduce) {
      result = AnimatedBuilder(
        animation: _waveCtrl!,
        builder: (_, child) {
          final v = Curves.easeOutCubic.transform(_waveCtrl!.value);
          return Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, (1 - v) * 14),
              child: Transform.scale(scale: 0.93 + v * 0.07, child: child),
            ),
          );
        },
        child: result,
      );
    }

    return result;
  }

  Widget _buildRadarDot(bool reduce, bool light) {
    final borderCol = light ? Colors.white : const Color(0xFF10182D);
    if (reduce || _fxCtrl == null) {
      return Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          shape: BoxShape.circle,
          border: Border.all(color: borderCol, width: 1.8),
        ),
      );
    }
    return SizedBox(
      width: 16,
      height: 16,
      child: AnimatedBuilder(
        animation: _fxCtrl!,
        builder: (_, __) {
          final p = (_fxCtrl!.value * 2.0) % 1.0;
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 0.7 + p * 1.1,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _ha(const Color(0xFFEF4444), (1.0 - p) * 0.85),
                      width: 1.8,
                    ),
                  ),
                ),
              ),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  shape: BoxShape.circle,
                  border: Border.all(color: borderCol, width: 1.6),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Custom 3D Glossy Layered Vector Icons for all 15 Home Grid Tiles
/// (Zero external packages, crisp at any DPI, matching Web index.html SVGs).
class _TileIconPainter extends CustomPainter {
  final String label;
  const _TileIconPainter(this.label);

  Paint _grad(Rect r, Color a, Color b) => Paint()
    ..isAntiAlias = true
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [a, b],
    ).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 36.0;
    canvas.save();
    canvas.scale(s, s);

    switch (label) {
      case 'Mock Tests':
        final r = const Rect.fromLTWH(6, 4, 20, 26);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(4)),
          _grad(r, const Color(0xFF3B82F6), const Color(0xFF1D4ED8)),
        );
        final lineP = Paint()..color = Colors.white;
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(10, 10, 10, 2.4), const Radius.circular(1.2)),
          lineP,
        );
        final subP = Paint()..color = const Color(0xFFBFDBFE);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(10, 15, 12, 2.4), const Radius.circular(1.2)),
          subP,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(10, 20, 8, 2.4), const Radius.circular(1.2)),
          subP,
        );
        final pen = Path()
          ..moveTo(23, 19)
          ..lineTo(30, 12)
          ..lineTo(33, 15)
          ..lineTo(26, 22)
          ..lineTo(22, 23)
          ..close();
        canvas.drawPath(
          pen,
          _grad(const Rect.fromLTWH(22, 12, 11, 11), const Color(0xFFFDE047), const Color(0xFFF97316)),
        );

      case 'PDF Library':
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(5, 21, 26, 8), const Radius.circular(3)),
          Paint()..color = const Color(0xFF2563EB),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(7, 14, 22, 8), const Radius.circular(3)),
          Paint()..color = const Color(0xFF10B981),
        );
        const rTop = Rect.fromLTWH(9, 7, 18, 8);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rTop, const Radius.circular(3)),
          _grad(rTop, const Color(0xFFF87171), const Color(0xFFDC2626)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(12, 10, 10, 2), const Radius.circular(1)),
          Paint()..color = _ha(Colors.white, 0.85),
        );

      case 'Free MCQs':
        const r = Rect.fromLTWH(5, 5, 26, 26);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(8)),
          _grad(r, const Color(0xFF38BDF8), const Color(0xFF2563EB)),
        );
        final chk = Path()
          ..moveTo(12, 18.5)
          ..lineTo(16.2, 22.5)
          ..lineTo(24.5, 13.5);
        canvas.drawPath(
          chk,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

      case 'Paid Batches':
        final base = Path()
          ..moveTo(9, 17.5)
          ..lineTo(9, 24)
          ..quadraticBezierTo(18, 30.5, 27, 24)
          ..lineTo(27, 17.5)
          ..close();
        canvas.drawPath(
          base,
          _grad(const Rect.fromLTWH(9, 17, 18, 12), const Color(0xFF334155), const Color(0xFF0F172A)),
        );
        final cap = Path()
          ..moveTo(18, 6)
          ..lineTo(33, 13.5)
          ..lineTo(18, 21)
          ..lineTo(3, 13.5)
          ..close();
        canvas.drawPath(
          cap,
          _grad(const Rect.fromLTWH(3, 6, 30, 15), const Color(0xFFFDE047), const Color(0xFFD97706)),
        );
        canvas.drawLine(
          const Offset(30, 14.5),
          const Offset(30, 20),
          Paint()
            ..color = const Color(0xFFF59E0B)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          const Offset(30, 21.5),
          2.2,
          Paint()..color = const Color(0xFFF59E0B),
        );

      case 'My Course':
        const rL = Rect.fromLTWH(5, 7.5, 13, 20.5);
        const rR = Rect.fromLTWH(18, 7.5, 13, 20.5);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rL,
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(2),
            bottomLeft: const Radius.circular(3),
          ),
          _grad(rL, const Color(0xFFFBBF24), const Color(0xFFD97706)),
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rR,
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(3),
            bottomRight: const Radius.circular(3),
          ),
          _grad(rR, const Color(0xFFF59E0B), const Color(0xFFB45309)),
        );
        final pW = Paint()..color = _ha(Colors.white, 0.85);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8.5, 12, 6, 2), const Radius.circular(1)),
          pW,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(21.5, 12, 6, 2), const Radius.circular(1)),
          pW,
        );

      case 'Queries':
        final bbl = Path()
          ..addOval(const Rect.fromLTWH(6, 6, 24, 20))
          ..moveTo(9, 22)
          ..lineTo(7, 29)
          ..lineTo(14, 25)
          ..close();
        canvas.drawPath(
          bbl,
          _grad(const Rect.fromLTWH(6, 6, 24, 23), const Color(0xFFA78BFA), const Color(0xFF6D28D9)),
        );
        final dP = Paint()..color = Colors.white;
        canvas.drawCircle(const Offset(13, 16), 2.0, dP);
        canvas.drawCircle(const Offset(18, 16), 2.0, dP);
        canvas.drawCircle(const Offset(23, 16), 2.0, dP);

      case 'Daily Quiz':
        const r = Rect.fromLTWH(5, 5, 26, 26);
        canvas.drawCircle(
          const Offset(18, 18),
          13,
          _grad(r, const Color(0xFF6366F1), const Color(0xFF1D4ED8)),
        );
        final qm = Path()
          ..moveTo(14.5, 14.5)
          ..cubicTo(14.5, 11.2, 22, 11.0, 22, 14.2)
          ..cubicTo(22, 16.5, 18, 17.2, 18, 20.2);
        canvas.drawPath(
          qm,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          const Offset(18, 24.5),
          1.9,
          Paint()..color = const Color(0xFFFDE047),
        );

      case 'Smart Revision':
        const r = Rect.fromLTWH(5, 5, 26, 26);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(8)),
          _grad(r, const Color(0xFF34D399), const Color(0xFF059669)),
        );
        final ar = Path()
          ..moveTo(11, 15.5)
          ..lineTo(23.5, 15.5)
          ..lineTo(20, 12)
          ..moveTo(25, 20.5)
          ..lineTo(12.5, 20.5)
          ..lineTo(16, 24);
        canvas.drawPath(
          ar,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

      case 'Progress':
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6, 20, 6, 10), const Radius.circular(2.5)),
          Paint()..color = const Color(0xFF34D399),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(15, 14, 6, 16), const Radius.circular(2.5)),
          Paint()..color = const Color(0xFF10B981),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(24, 8, 6, 22), const Radius.circular(2.5)),
          Paint()..color = const Color(0xFF047857),
        );
        final tr = Path()
          ..moveTo(7, 15)
          ..lineTo(16, 10)
          ..lineTo(27, 5);
        canvas.drawPath(
          tr,
          Paint()
            ..color = const Color(0xFFF59E0B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round,
        );

      case 'Downloads':
        const r = Rect.fromLTWH(6, 22, 24, 8);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(3.5)),
          _grad(r, const Color(0xFFA78BFA), const Color(0xFF6D28D9)),
        );
        final ar = Path()
          ..moveTo(18, 6)
          ..lineTo(18, 20)
          ..moveTo(12.5, 14.5)
          ..lineTo(18, 20)
          ..lineTo(23.5, 14.5);
        canvas.drawPath(
          ar,
          Paint()
            ..color = const Color(0xFF7C3AED)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

      case 'Mistake Book':
        const r = Rect.fromLTWH(8, 5, 20, 26);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(4)),
          _grad(r, const Color(0xFF14B8A6), const Color(0xFF0F766E)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8, 5, 5, 26), const Radius.circular(2)),
          Paint()..color = const Color(0xFF065F46),
        );
        final xp = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(17, 14), const Offset(23, 20), xp);
        canvas.drawLine(const Offset(23, 14), const Offset(17, 20), xp);

      case 'Pocket Formulas':
        final bolt = Path()
          ..moveTo(20.5, 4)
          ..lineTo(8.5, 20)
          ..lineTo(17.5, 20)
          ..lineTo(15.5, 32)
          ..lineTo(27.5, 16)
          ..lineTo(18.5, 16)
          ..close();
        canvas.drawPath(
          bolt,
          _grad(const Rect.fromLTWH(8, 4, 20, 28), const Color(0xFFFDE047), const Color(0xFFF97316)),
        );

      case 'More Tools':
        final h = Path()
          ..moveTo(13, 11)
          ..lineTo(13, 8.5)
          ..quadraticBezierTo(13, 6.5, 15, 6.5)
          ..lineTo(21, 6.5)
          ..quadraticBezierTo(23, 6.5, 23, 8.5)
          ..lineTo(23, 11);
        canvas.drawPath(
          h,
          Paint()
            ..color = const Color(0xFF6D28D9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );
        const r = Rect.fromLTWH(5, 11, 26, 19);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(4.5)),
          _grad(r, const Color(0xFFC084FC), const Color(0xFF7C3AED)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(15, 17, 6, 4), const Radius.circular(1.5)),
          Paint()..color = const Color(0xFFFDE047),
        );

      case 'Smart Study':
        final fin = Path()
          ..moveTo(12, 19)
          ..lineTo(7.5, 20.5)
          ..lineTo(10.5, 23.5)
          ..close()
          ..moveTo(17, 24)
          ..lineTo(15.5, 28.5)
          ..lineTo(12.5, 25.5)
          ..close();
        canvas.drawPath(fin, Paint()..color = const Color(0xFFF97316));
        final body = Path()
          ..moveTo(27, 9)
          ..quadraticBezierTo(16, 10, 12, 19)
          ..lineTo(17, 24)
          ..quadraticBezierTo(26, 20, 27, 9)
          ..close();
        canvas.drawPath(
          body,
          _grad(const Rect.fromLTWH(12, 9, 15, 15), const Color(0xFFEC4899), const Color(0xFF7C3AED)),
        );
        canvas.drawCircle(const Offset(21, 15), 2.4, Paint()..color = Colors.white);
        canvas.drawCircle(const Offset(10.5, 25.5), 2.1, Paint()..color = const Color(0xFFFDE047));

      default: // Study Tools
        final wrench = Path()
          ..moveTo(25.5, 7.5)
          ..cubicTo(22.5, 6.2, 19.2, 7.4, 17.8, 10.2)
          ..lineTo(17.8, 14.4)
          ..lineTo(9.2, 23.0)
          ..cubicTo(7.8, 24.4, 9.6, 28.6, 13.6, 27.4)
          ..lineTo(22.2, 18.8)
          ..lineTo(26.5, 18.4)
          ..cubicTo(29.8, 16.8, 30.4, 13.4, 29.1, 11.1)
          ..lineTo(25.4, 14.8)
          ..lineTo(21.8, 11.2)
          ..close();
        canvas.drawPath(
          wrench,
          _grad(const Rect.fromLTWH(8, 7, 22, 21), const Color(0xFF818CF8), const Color(0xFF4F46E5)),
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TileIconPainter oldDelegate) =>
      oldDelegate.label != label;
}
