import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/tap_blink_store.dart';
import '../widgets/soft_gold_shimmer.dart';

/// Font size (85% - 150%) + Reading Mode (Normal / Sepia / Night).
/// Web YSH PLUS 3 ke bilkul barabar.
class ReadingModeScreen extends StatelessWidget {
  const ReadingModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppTheme.fontPercent, AppTheme.readMode, AppTheme.light, TapBlinkStore.mode, ShimmerStore.mode]),
      builder: (context, _) {
        final f = AppTheme.fontPercent.value;
        TapBlinkStore.ensureLoaded();
        ShimmerStore.ensureLoaded();
        final mode = AppTheme.readMode.value;
        final blinkMode = TapBlinkStore.mode.value;
        final shimmerMode = ShimmerStore.mode.value;
        final idx = AppTheme.fontSteps.indexOf(f);
        return Scaffold(
          appBar: AppBar(title: const Text('Font, Reading & Effects')),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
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
                      'Text size / अक्षर का आकार',
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: idx > 0 ? () => AppTheme.setFontPercent(AppTheme.fontSteps[idx - 1]) : null,
                          child: const Text('A−'),
                        ),
                        SizedBox(
                          width: 72,
                          child: Text(
                            '$f%',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: idx >= 0 && idx < AppTheme.fontSteps.length - 1
                              ? () => AppTheme.setFontPercent(AppTheme.fontSteps[idx + 1])
                              : null,
                          child: const Text('A+'),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: f == 100 ? null : () => AppTheme.setFontPercent(100),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppC.card2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Sample: The quick brown fox jumps over the lazy dog.\nनमूना: सफलता मेहनत से मिलती है।',
                        style: TextStyle(color: AppC.text, fontSize: 14, height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Mock test ke sawal aur options par bhi lagta hai. / मॉक टेस्ट के सवाल-विकल्पों पर भी लागू।',
                      style: TextStyle(color: AppC.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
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
                      'Reading mode / रीडिंग मोड',
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _modeChip('normal', '☀️ Normal', mode == 'normal'),
                        _modeChip('sepia', '📜 Sepia', mode == 'sepia'),
                        _modeChip('night', '🌙 Night', mode == 'night'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Sepia: kagaz jaisa halka peela, aankhon par aaram. Night: kam roshni mein, neeli roshni kam wala garam dark mode. Normal mein upar wala Dark/Light theme chalta hai.',
                      style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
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
                      '✨ 3D Tap Blink Color',
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _blinkChip('multi', '🌈 Multi-Color', blinkMode == 'multi'),
                        _blinkChip('gold', '⚡ Gold', blinkMode == 'gold'),
                        _blinkChip('cyan', '💎 Cyan Neon', blinkMode == 'cyan'),
                        _blinkChip('off', 'Off', blinkMode == 'off'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Kisi bhi Grid, Card ya Bottom Nav par fast tap karne par instant color blink style chunein (default: Multi-Color).',
                      style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppC.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppC.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🌈 Home Grid & Bottom Nav Shimmer',
                      style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _shimmerChip('pastel', '🌈 Ultra-Light', shimmerMode == 'pastel'),
                        _shimmerChip('aurora', '✨ Soft Aurora', shimmerMode == 'aurora'),
                        _shimmerChip('pearl', '🫧 Thin Pearl', shimmerMode == 'pearl'),
                        _shimmerChip('off', 'Off', shimmerMode == 'off'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Homescreen ki Grid tiles aur Bottom Nav par halka multicolour shimmer style chunein (default: Ultra-Light).',
                      style: TextStyle(color: AppC.muted, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _modeChip(String key, String label, bool active) {
    return GestureDetector(
      onTap: () => AppTheme.setReadMode(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppC.gold : AppC.card2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? AppC.accent : AppC.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppC.onGold : AppC.text,
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }

  Widget _blinkChip(String key, String label, bool active) {
    return GestureDetector(
      onTap: () => TapBlinkStore.setMode(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppC.gold : AppC.card2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? AppC.accent : AppC.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppC.onGold : AppC.text,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _shimmerChip(String key, String label, bool active) {
    return GestureDetector(
      onTap: () => ShimmerStore.setMode(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppC.gold : AppC.card2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? AppC.accent : AppC.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppC.onGold : AppC.text,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
