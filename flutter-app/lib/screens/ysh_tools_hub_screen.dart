import 'package:flutter/material.dart';
import '../app_colors.dart';
import 'alphabet_trainer_screen.dart';
import 'analytics_screen.dart';
import 'aspirant_id_card_screen.dart';
import 'audio_revision_screen.dart';
import 'auto_time_usage_screen.dart';
import 'backup_screen.dart';
import 'brain_warmup_screen.dart';
import 'challenge_screen.dart';
import 'cutoff_simulator_screen.dart';
import 'daily_study_card_screen.dart';
import 'english_drill_screen.dart';
import 'exam_rapid_drill_screen.dart';
import 'gk_match_screen.dart';
import 'global_search_screen.dart';
import 'multi_exam_tracker_screen.dart';
import 'pdf_bookmarks_screen.dart';
import 'rc_speed_reader_screen.dart';
import 'reading_mode_screen.dart';
import 'sound_mixer_screen.dart';
import 'study_heatmap_screen.dart';
import 'study_timer_screen.dart';
import 'typing_test_screen.dart';
import 'vocab_revision_screen.dart';
import 'weekly_planner_screen.dart';

/// More Tools / और टूल्स hub (all zero-Firestore local tools, synced with Web).
class YshToolsHubScreen extends StatelessWidget {
  const YshToolsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tools = <_ToolDef>[
      _ToolDef('🪪', 'Digital Aspirant ID Card', 'Apna official Yash Study Hub Aspirant ID Card share karein', () => const AspirantIdCardScreen()),
      _ToolDef('⏱️', 'Auto Study Time Usage', 'PDF, Mocks, Videos aur Study ka auto-tracked samay', () => const AutoTimeUsageScreen()),
      _ToolDef('📈', 'Analytics / एनालिटिक्स', 'Mock test score, subject-wise accuracy, rank & percentile', () => const AnalyticsScreen()),
      _ToolDef('🟩', '84d Heatmap & Score Trend', '84-day consistency heatmap + mock score graph', () => const StudyHeatmapScreen()),
      _ToolDef('🗓️', 'Weekly Planner / प्लानर', 'Din ke hisab se study plan, timer se auto-tick', () => const WeeklyPlannerScreen()),
      _ToolDef('📖', 'Vocab Revision / वोकैब', 'Spaced repetition se words yaad karein', () => const VocabRevisionScreen()),
      _ToolDef('⌨️', 'Typing Test / टाइपिंग टेस्ट', 'English & Hindi live WPM & accuracy', () => const TypingTestScreen()),
      _ToolDef('🧩', 'Brain Warm-up / ब्रेन वॉर्म-अप', 'Roz ka 2-min Number Series & logic challenge', () => const BrainWarmupScreen()),
      _ToolDef('🔢', 'Exam Rapid Drills', 'Number Series, Quadratic (x vs y), % / Squares / Cubes', () => const ExamRapidDrillScreen()),
      _ToolDef('🔤', 'Spellings & Phrasal Verbs', 'Misspelled words, Confusing pairs & Phrasal verbs', () => const EnglishDrillScreen()),
      _ToolDef('🔤', 'Alphabet Speed Trainer', 'A=1..Z=26 & A↔Z Opposite pairs + EJOTY table', () => const AlphabetTrainerScreen()),
      _ToolDef('🧩', 'Tap-to-Match Static GK', 'Banking HQ, National Parks, Dams & Polity Articles', () => const GkMatchScreen()),
      _ToolDef('📖', 'RC Speed Reader', 'Reading Comprehension WPM trainer + live word pacer', () => const RcSpeedReaderScreen()),
      _ToolDef('🎯', 'Cutoff & Safe-Attempt Simulator', 'Projected score, negative loss & safe attempts calculator', () => const CutoffSimulatorScreen()),
      _ToolDef('🏆', '7-Day Personal Challenge', 'Daily check-in challenge & Trophy Room (+50 XP)', () => const ChallengeScreen()),
      _ToolDef('🎧', 'Custom Focus Sound Mixer', 'Soft Rain, Brown Noise & 174 Hz Lo-Fi Hum (offline)', () => const SoundMixerScreen()),
      _ToolDef('🎯', 'Multi-Exam Countdown', 'Multiple exam dates, days left & personal checklist', () => const MultiExamTrackerScreen()),
      _ToolDef('🔊', 'Audio Revision Mode', 'Words, Phrasal Verbs & Notes sun kar revise karein', () => const AudioRevisionScreen()),
      _ToolDef('🔖', 'PDF Page Bookmarks', 'Saved PDF page numbers aur quick margin notes', () => const PdfBookmarksScreen()),
      _ToolDef('🖼️', 'Daily Study Card PNG', 'Apna daily progress card image share karein', () => const DailyStudyCardScreen()),
      _ToolDef('🍅', 'Pomodoro Timer', '15–60 min focus timer, kisi bhi screen par chalta rahega', () => const StudyTimerScreen()),
      _ToolDef('🔎', 'Search / खोजें', 'Batch, video, PDF, mock ya notes khojein', () => const GlobalSearchScreen()),
      _ToolDef('🔆', 'Font, Reading & 3D Blink', 'Text size, Sepia/Night mode & 3D tap blink color', () => const ReadingModeScreen()),
      _ToolDef('📁', 'Backup / बैकअप', 'Progress ki file export / import', () => const BackupScreen()),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('More Tools / और टूल्स')),
      body: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: tools.length,
        itemBuilder: (context, i) {
          final t = tools[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: ListTile(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => t.builder())),
              leading: Text(t.emoji, style: const TextStyle(fontSize: 24)),
              title: Text(t.title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text(t.sub, style: TextStyle(color: AppC.muted, fontSize: 12)),
              trailing: Icon(Icons.chevron_right, color: AppC.muted),
            ),
          );
        },
      ),
    );
  }
}

class _ToolDef {
  final String emoji;
  final String title;
  final String sub;
  final Widget Function() builder;
  const _ToolDef(this.emoji, this.title, this.sub, this.builder);
}
