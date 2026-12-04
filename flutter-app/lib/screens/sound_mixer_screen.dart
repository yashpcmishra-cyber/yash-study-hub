import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/sound_mixer_service.dart';

/// Custom Focus Sound Mixer (Soft Rain + Deep Brown Noise + 174 Hz Calm Lo-Fi Hum).
/// Synthesized natively in Android AudioTrack — 0 MB downloads, works 100% offline.
/// Matches Web #/mixer.
class SoundMixerScreen extends StatelessWidget {
  const SoundMixerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mixer = SoundMixerService.instance;
    return AnimatedBuilder(
      animation: mixer,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('🎧 Custom Focus Sound Mixer')),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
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
                    _slider(
                      '🌧️ Soft Rain',
                      mixer.rain,
                      (v) => mixer.setVolumes(rain: v.round()),
                    ),
                    _slider(
                      '🌊 Deep Brown Noise (Library)',
                      mixer.brown,
                      (v) => mixer.setVolumes(brown: v.round()),
                    ),
                    _slider(
                      '🔔 Calm Lo-Fi Hum (174 Hz)',
                      mixer.hum,
                      (v) => mixer.setVolumes(hum: v.round()),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (mixer.playing) {
                            await mixer.stop();
                          } else {
                            final ok = await mixer.start();
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Could not start sound mixer on this device.')),
                              );
                            }
                          }
                        },
                        child: Text(mixer.playing ? '⏹ Stop Mixer' : '▶️ Play Study Mix'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Auto-Stop:', style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        for (final m in const [0, 15, 30, 60])
                          ChoiceChip(
                            label: Text(m == 0 ? 'Off' : '${m}m'),
                            selected: mixer.sleepMin == m,
                            onSelected: (_) {
                              mixer.setSleepTimer(
                                m,
                                onAutoStop: () {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('🎧 Sound Mixer auto-stopped')),
                                    );
                                  }
                                },
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(m == 0 ? 'Sleep timer off' : '⏱️ Auto-stop set for $m min'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '100% Native Procedural Audio — 0 MB data, bina internet bhi chalta hai.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppC.muted, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _slider(String label, int val, ValueChanged<double> onChanged) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 13.5)),
            Text('$val%', style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
        ),
        Slider(
          value: val.toDouble(),
          min: 0,
          max: 100,
          divisions: 20,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
