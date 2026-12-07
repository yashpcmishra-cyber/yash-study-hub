import 'dart:async';
import 'package:flutter/material.dart';
import 'net_image.dart';
import '../models/models.dart';
import '../utils/open_link.dart';
import '../app_colors.dart';

/// Auto-scrolling 16:9 image slider for the Home screen, fed entirely by
/// whatever banners the admin has uploaded (Admin Panel -> Banners tab).
/// Renders nothing at all when there are no banners yet, so a fresh
/// install with an empty `banners` collection never shows blank space.
class BannerCarousel extends StatefulWidget {
  final List<BannerModel> banners;
  // Called when a banner that is linked to a paid batch is tapped.
  final void Function(String batchId)? onOpenBatch;
  const BannerCarousel({super.key, required this.banners, this.onOpenBatch});

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.banners.length < 2) return; // nothing to auto-scroll between
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.banners.length;
      if (next == 0) {
        // Wrap around to the first slide without a fast rewind through all slides.
        _controller.jumpToPage(0);
      } else {
        _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
      }
    });
  }

  @override
  void didUpdateWidget(covariant BannerCarousel old) {
    super.didUpdateWidget(old);
    // Admin can add/delete banners live (Firestore stream) — keep the
    // index in range and restart the timer against the new count.
    if (old.banners.length != widget.banners.length) {
      if (_index >= widget.banners.length) _index = 0;
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();
    final isLight = AppTheme.effectiveLight;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: isLight
                    ? const Color(0xFF0F1752).withAlpha(56)
                    : Colors.black.withAlpha(115),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.banners.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final b = widget.banners[i];
                  final batchId = b.batchId;
                  final slide = GestureDetector(
                    onTap: batchId != null
                        ? () => widget.onOpenBatch?.call(batchId)
                        : (b.linkUrl != null ? () => openExternalLink(context, b.linkUrl) : null),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SafeNetImage(
                          url: b.imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          // The slide is only ~1080 px wide on a phone. Decode it at that size: a 5504 x 3072
                          // photo would otherwise be decoded at full size (~67 MB of RAM) and can stay blank.
                          cacheWidth: 1080,
                          placeholder: (_) => Container(color: AppC.card2, alignment: Alignment.center, child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
                          error: (_) => Container(
                            color: AppC.card2,
                            child: Icon(Icons.image_not_supported, color: AppC.muted),
                          ),
                        ),
                        // Banner linked to a batch = "Pay & Get" button.
                        if (batchId != null)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppC.gold,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2))],
                              ),
                              child: const Text('Pay & Get', style: TextStyle(color: AppC.onGold, fontWeight: FontWeight.bold, fontSize: 12.5)),
                            ),
                          ),
                      ],
                    ),
                  );
                  if (reduce) return slide;
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (_, child) {
                      double dist = 0.0;
                      if (_controller.hasClients && _controller.position.haveDimensions) {
                        dist = ((_controller.page ?? _index.toDouble()) - i).abs().clamp(0.0, 1.0);
                      }
                      final scale = 1.0 - dist * 0.06;
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: slide,
                  );
                },
              ),
            ),
          ),
        ),
        if (widget.banners.length > 1) ...[
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.banners.length,
              (i) {
                final active = _index == i;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    gradient: active
                        ? LinearGradient(
                            colors: isLight
                                ? const [Color(0xFF1D4ED8), Color(0xFF3B82F6)]
                                : const [Color(0xFFFFD400), Color(0xFFF59E0B)],
                          )
                        : null,
                    color: active ? null : AppC.dotOff,
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
