import 'package:flutter/material.dart';
import '../services/remote_flags.dart';
import '../widgets/exam_boost_card.dart';
import '../widgets/more_tools_card.dart';
import '../widgets/smart_study_card.dart';
import '../widgets/study_tools_card.dart';

/// Home Grid 1: Smart Study (Today's Plan, Speed Maths, Syllabus, Weekly Report)
/// + Exam Boost (Reasoning Drill, GK Flash Quiz, Exam Tracker, Ready Reckoner).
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

/// Home Grid 2: Study Tools (Badges, Study Timer, Saved Questions, Flashcards)
/// + More Tools (My Notes, Important Days, Calculators, Exam Checklist).
class StudyToolsHubScreen extends StatelessWidget {
  const StudyToolsHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Study & Exam Tools')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: const [
          StudyToolsCard(),
          SizedBox(height: 12),
          MoreToolsCard(),
          SizedBox(height: 10),
        ],
      ),
    );
  }
}
