import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/remote_flags.dart';
import '../widgets/exam_boost_card.dart';
import '../widgets/more_tools_card.dart';
import '../widgets/smart_study_card.dart';
import '../widgets/study_tools_card.dart';
import 'alphabet_trainer_screen.dart';
import 'audio_revision_screen.dart';
import 'challenge_screen.dart';
import 'cutoff_simulator_screen.dart';
import 'daily_study_card_screen.dart';
import 'english_drill_screen.dart';
import 'exam_rapid_drill_screen.dart';
import 'gk_match_screen.dart';
import 'multi_exam_tracker_screen.dart';
import 'pdf_bookmarks_screen.dart';
import 'rc_speed_reader_screen.dart';
import 'sound_mixer_screen.dart';
import 'mini_di_screen.dart';
import 'inequality_syllogism_screen.dart';
import 'descriptive_lab_screen.dart';
import 'visual_india_gk_screen.dart';
import '../widgets/scratchpad_overlay.dart';

Widget _quickGridCard(BuildContext context, String heading, List<_HubTile> items) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppC.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppC.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(heading, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.85,
          children: items.map((t) {
            return InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => t.builder())),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppC.card2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppC.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${t.emoji} ${t.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 12.5)),
                    const SizedBox(height: 2),
                    Text(t.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppC.muted, fontSize: 11)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    ),
  );
}

class _HubTile {
  final String emoji;
  final String title;
  final String sub;
  final Widget Function() builder;
  const _HubTile(this.emoji, this.title, this.sub, this.builder);
}

/// Home Grid: Smart Study & Boost
class SmartStudyHubScreen extends StatelessWidget {
  const SmartStudyHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Study & Boost')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const SmartStudyCard(),
          const SizedBox(height: 12),
          _quickGridCard(context, '⚡ Exam Practice & Drills', [
            _HubTile('🔢', 'Exam Rapid Drills', 'Series, Quadratic, %', () => const ExamRapidDrillScreen()),
            _HubTile('🔤', 'Spellings & Pairs', 'Confusing & Phrasal', () => const EnglishDrillScreen()),
            _HubTile('🔤', 'Alphabet Trainer', 'A=1..Z=26 & A↔Z', () => const AlphabetTrainerScreen()),
            _HubTile('🧩', 'GK Match Game', 'Parks, HQ, Polity', () => const GkMatchScreen()),
            _HubTile('📖', 'RC Speed Reader', 'WPM & Pacer', () => const RcSpeedReaderScreen()),
            _HubTile('🔊', 'Audio Revision', 'Hands-free listen', () => const AudioRevisionScreen()),
            _HubTile('📊', 'Mini DI Trainer', 'Tables, Charts & 30s', () => const MiniDiScreen()),
            _HubTile('⚖️', 'Inequality & Syllogism', '5-Opt Banking Drill', () => const InequalitySyllogismScreen()),
            _HubTile('📄', 'Descriptive Lab', 'Essay & Letter 250w', () => const DescriptiveLabScreen()),
            _HubTile('🗺️', 'Visual India GK', 'Interactive Map Quiz', () => const VisualIndiaGkScreen()),
          ]),
          if (RemoteFlags.on('feature_exam_boost')) ...[
            const SizedBox(height: 12),
            const ExamBoostCard(),
          ],
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

/// Home Grid: Study & Exam Tools
class StudyToolsHubScreen extends StatelessWidget {
  const StudyToolsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Study & Exam Tools')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const StudyToolsCard(),
          const SizedBox(height: 12),
          _quickGridCard(context, '✨ Extra Study Utilities', [
            _HubTile('🎯', 'Multi-Exam Tracker', 'Countdowns & tasks', () => const MultiExamTrackerScreen()),
            _HubTile('🔖', 'PDF Bookmarks', 'Saved page notes', () => const PdfBookmarksScreen()),
            _HubTile('🖼️', 'Daily Study Card', 'Shareable PNG card', () => const DailyStudyCardScreen()),
            _HubTile('🎯', 'Cutoff Simulator', 'Safe attempts calc', () => const CutoffSimulatorScreen()),
            _HubTile('🏆', '7-Day Challenge', 'Trophy unlock', () => const ChallengeScreen()),
            _HubTile('🎧', 'Sound Mixer', 'Rain & Lo-Fi mix', () => const SoundMixerScreen()),
            _HubTile('✍️', 'Live Rough Sheet', 'On-screen Scratchpad', () => const ScratchpadScreen()),
          ]),
          const SizedBox(height: 12),
          const MoreToolsCard(),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}
