import 'dart:async';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/tap_blink_store.dart';

/// A drop-in replacement for [Card] that adds a tactile "3D" feel: a soft
/// drop-shadow gives it depth at rest, and on tap it sinks slightly (shadow
/// softens, card scales down a touch) then springs back up on release —
/// like a real button being pressed.
///
/// Usage is the same shape as Card + InkWell:
///   DepthCard(
///     onTap: () => ...,
///     child: ListTile(...),
///   )
class DepthCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry margin;

  /// How far the card shrinks while pressed (1.0 = no shrink). The default
  /// keeps the original subtle 0.97 used everywhere else in the app.
  final double pressScale;

  /// Extra lightening (0.0 to 1.0) of the card colour while pressed, so the
  /// "sink" is easier to see on the dark background. 0 = off (the default).
  final double pressBrighten;

  /// Optional coloured glow. When set, the card gets a soft glow around it, a
  /// thin lit edge, a top-to-bottom shading and a glossy highlight on its top
  /// half - so it looks like a raised 3D block. Null (default) = old look.
  final Color? glowColor;

  const DepthCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.margin = const EdgeInsets.only(bottom: 10),
    this.pressScale = 0.97,
    this.pressBrighten = 0.0,
    this.glowColor,
  });

  @override
  State<DepthCard> createState() => _DepthCardState();
}

class _DepthCardState extends State<DepthCard> {
  bool _pressed = false;
  TapBlinkColors? _blink;
  Timer? _blinkTimer;

  @override
  void dispose() {
    _blinkTimer?.cancel();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (widget.onTap == null) return; // nothing tappable, no press feedback
    if (value) {
      final b = TapBlinkStore.next(isLight: AppTheme.isLight);
      _blinkTimer?.cancel();
      if (b != null) {
        _blinkTimer = Timer(const Duration(milliseconds: 210), () {
          if (mounted) setState(() => _blink = null);
        });
      }
      setState(() {
        _pressed = true;
        _blink = b;
      });
    } else {
      setState(() => _pressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLight = AppTheme.isLight;
    // Light theme me yellow glow safed par dikhta nahi, isliye halka blue glow.
    final glow = (widget.glowColor != null && isLight) ? const Color(0xFF3F5BD9) : widget.glowColor;
    final baseColor = widget.color ?? AppC.cardA80;
    final blink = _blink;
    final cardColor = blink != null
        ? blink.bg
        : ((_pressed && widget.pressBrighten > 0)
            ? (Color.lerp(baseColor, isLight ? const Color(0xFF9FB0F5) : Colors.white, widget.pressBrighten) ?? baseColor)
            : baseColor);

    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: widget.borderRadius,
        // Glow mode: lighter at the top, a touch darker at the bottom =
        // rounded 3D body that still stands out on a very dark background.
        gradient: glow == null
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isLight
                    ? [
                        cardColor,
                        cardColor,
                        Color.lerp(cardColor, const Color(0xFFDCE3FF), 0.8) ?? cardColor, // light: neeche halka blue-grey
                      ]
                    : [
                        Color.lerp(cardColor, const Color(0xFF2A3F9E), 0.18) ?? cardColor, // top: bahut halka blue touch
                        cardColor,
                        Color.lerp(cardColor, Colors.black, 0.35) ?? cardColor, // bottom: deep dark blue
                      ],
                stops: const [0.0, 0.5, 1.0],
              ),
        // Thin lit edge in the glow colour.
        border: blink != null ? Border.all(color: blink.ring, width: 1.8) : (glow == null ? (isLight ? Border.all(color: AppC.line) : null) : Border.all(color: glow.withOpacity(_pressed ? 0.85 : 0.6), width: 1.4)),
        // Glow mode paints its shadow + glow OUTSIDE the card only (see
        // _RaisedGlowPainter), so nothing tints the inside of the card.
        boxShadow: glow != null
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(isLight ? (_pressed ? 0.06 : 0.14) : (_pressed ? 0.18 : 0.38)),
                  blurRadius: _pressed ? 4 : 12,
                  offset: Offset(0, _pressed ? 1 : 5),
                ),
                // A faint highlight on top gives the surface a subtle raised
                // look even when it isn't being pressed.
                if (!_pressed) BoxShadow(color: Colors.white.withOpacity(0.03), blurRadius: 0, offset: const Offset(0, 1)),
              ],
      ),
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: glow == null
            ? Material(color: Colors.transparent, child: widget.child)
            : Stack(
                fit: StackFit.expand, // content stays centred in the whole tile
                children: [
                  Material(color: Colors.transparent, child: widget.child),
                  // Glossy shine over the top of the tile; taps pass through.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 30,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white.withOpacity(0.07), Colors.white.withOpacity(0.0)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    if (glow != null) {
      card = CustomPaint(
        painter: _RaisedGlowPainter(
          color: glow,
          radius: widget.borderRadius.resolve(TextDirection.ltr),
          pressed: _pressed,
        ),
        child: card,
      );
    }

    return Padding(
      padding: widget.margin,
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? widget.pressScale : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: card,
        ),
      ),
    );
  }
}

/// Draws a soft dark drop-shadow and a coloured glow, but ONLY outside the
/// card's rounded edge - so the inside of the card keeps its own clean colour.
class _RaisedGlowPainter extends CustomPainter {
  _RaisedGlowPainter({required this.color, required this.radius, required this.pressed}) : light = AppTheme.isLight;

  final Color color;
  final BorderRadius radius;
  final bool pressed;
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final rrect = radius.toRRect(bounds);
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(bounds.inflate(80)),
      Path()..addRRect(rrect),
    );
    canvas.save();
    canvas.clipPath(outside);
    // Crisp 3D clay bottom bevel edge (GPU-isolated, zero layout shift).
    canvas.drawRRect(
      rrect.shift(Offset(0, pressed ? 1 : 4)),
      Paint()..color = light ? const Color(0xFFD4B233) : const Color(0xFF6E5910),
    );
    canvas.drawRRect(
      rrect.shift(Offset(0, pressed ? 1 : 5)),
      Paint()
        ..color = Colors.black.withOpacity(light ? (pressed ? 0.06 : 0.16) : (pressed ? 0.18 : 0.38))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, pressed ? 2 : 6),
    );
    // Neon glow: wide soft halo + tight bright halo, both in the border colour.
    canvas.drawRRect(
      rrect.inflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = color.withOpacity(pressed ? 0.14 : 0.18)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, pressed ? 7 : 12),
    );
    canvas.drawRRect(
      rrect.inflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color.withOpacity(pressed ? 0.26 : 0.32)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, pressed ? 2.5 : 4),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RaisedGlowPainter old) => old.color != color || old.radius != radius || old.pressed != pressed || old.light != light;
}
