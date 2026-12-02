import 'dart:math';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/xp_store.dart';

class _EngQ {
  final String prompt;
  final List<String> opts;
  final int ci;
  final String exp;
  const _EngQ(this.prompt, this.opts, this.ci, this.exp);
}

/// Misspelled Words, Confusing Pairs & Phrasal Verbs (100% offline, 0 Firestore calls).
class EnglishDrillScreen extends StatefulWidget {
  const EnglishDrillScreen({super.key});

  static const List<List<String>> phrasalVerbs = [
    ['Call off', 'To cancel / रद्द करना', 'The outdoor event was called off due to heavy rain.'],
    ['Put off', 'To postpone / टालना', 'Never put off today’s revision until tomorrow.'],
    ['Look into', 'To investigate / जाँच करना', 'A special committee will look into the discrepancy.'],
    ['Carry out', 'To execute or perform / पूरा करना', 'The team carried out the audit smoothly.'],
    ['Break down', 'To stop working or fail / खराब हो जाना', 'The delivery van broke down on the highway.'],
    ['Give up', 'To quit or surrender / हार मान लेना', 'Stay consistent and never give up on your target.'],
    ['Come across', 'To find by chance / अचानक मिलना', 'I came across a great shortcut formula while revising.'],
    ['Cut down on', 'To reduce consumption / कम करना', 'He decided to cut down on unnecessary screen time.'],
    ['Do away with', 'To abolish or remove / समाप्त करना', 'Digital filing helped do away with bulky paperwork.'],
    ['Fall through', 'To fail to happen / असफल हो जाना', 'The merger fell through after pricing disagreements.'],
    ['Get over', 'To recover from / उबरना', 'It took her a week to get over the flu.'],
    ['Look forward to', 'To await eagerly / उत्सुकता से प्रतीक्षा करना', 'We look forward to your feedback on the draft.'],
    ['Run out of', 'To exhaust a supply / खत्म हो जाना', 'The printer ran out of ink mid-session.'],
    ['Turn down', 'To reject an offer / अस्वीकार करना', 'She turned down the transfer to stay near her family.'],
    ['Take over', 'To assume control / कार्यभार संभालना', 'The new director will take over next Monday.'],
    ['Set up', 'To establish / स्थापित करना', 'They set up a rural helpline for farmers.'],
    ['Bring up', 'To raise a topic / मुद्दा उठाना', 'He brought up the issue of exam dates in the meeting.'],
    ['Keep up with', 'To stay at the same pace / बराबरी बनाए रखना', 'Read daily summaries to keep up with current events.'],
  ];

  @override
  State<EnglishDrillScreen> createState() => _EnglishDrillScreenState();
}

class _EnglishDrillScreenState extends State<EnglishDrillScreen> {
  final Random _rng = Random();
  int _tab = 0; // 0 = Spellings, 1 = Confusing Pairs, 2 = Phrasal Verbs
  bool _listMode = false;
  late _EngQ _q;
  int? _picked;
  int _ok = 0;
  int _tot = 0;

  static const List<List<dynamic>> _spellings = [
    ['Accommodate', ['Acommodate', 'Accomodate', 'Acomodate'], 'समायोजित करना / ठहरने की जगह देना'],
    ['Bureaucracy', ['Bureacracy', 'Burocracy', 'Beaurocracy'], 'नौकरशाही'],
    ['Millennium', ['Milennium', 'Millenium', 'Milenium'], 'सहस्राब्दी (1000 वर्ष)'],
    ['Maintenance', ['Maintainance', 'Maintenence', 'Maintanance'], 'रखरखाव'],
    ['Occurrence', ['Occurence', 'Ocurrence', 'Occurrance'], 'घटना'],
    ['Questionnaire', ['Questionaire', 'Questionnair', 'Questioneer'], 'प्रश्नावली'],
    ['Liaison', ['Liason', 'Liasion', 'Liaisson'], 'संपर्क / तालमेल'],
    ['Entrepreneur', ['Entreprenuer', 'Enterpreneur', 'Entrepeneur'], 'उद्यमी'],
    ['Surveillance', ['Surveilance', 'Survellance', 'Survaillance'], 'निगरानी'],
    ['Privilege', ['Privilage', 'Priviledge', 'Privelege'], 'विशेषाधिकार'],
    ['Embarrass', ['Embarass', 'Embarras', 'Embaras'], 'शर्मिंदा करना'],
    ['Perseverance', ['Perseverence', 'Perserverance', 'Perseveranse'], 'दृढ़ता / लगातार प्रयास'],
    ['Conscientious', ['Conscientous', 'Consciencious', 'Consientious'], 'कर्तव्यनिष्ठ'],
    ['Guarantee', ['Gaurantee', 'Garantee', 'Guarentee'], 'गारंटी'],
    ['Pronunciation', ['Pronounciation', 'Pronunciaton', 'Pronuncation'], 'उच्चारण'],
    ['Separate', ['Seperate', 'Seperete', 'Saperate'], 'अलग करना'],
    ['Necessary', ['Neccessary', 'Necesary', 'Neccesary'], 'आवश्यक'],
    ['Vacuum', ['Vaccum', 'Vacume', 'Vacum'], 'निर्वात / खाली स्थान'],
    ['Lieutenant', ['Leutenant', 'Lietenant', 'Lieutanant'], 'लेफ्टिनेंट'],
    ['Exaggerate', ['Exagerate', 'Exagerrate', 'Exaggerrate'], 'बढ़ा-चढ़ाकर कहना'],
    ['Committee', ['Comittee', 'Commitee', 'Comitee'], 'समिति'],
    ['Etiquette', ['Ettiquette', 'Etiquete', 'Etiquet'], 'शिष्टाचार'],
    ['Supersede', ['Supercede', 'Superseed', 'Superscede'], 'स्थान लेना'],
    ['Occasionally', ['Ocasionally', 'Occassionally', 'Ocasionaly'], 'कभी-कभी'],
    ['Receive', ['Recieve', 'Receve', 'Resieve'], 'प्राप्त करना'],
  ];

  static const List<List<String>> _confusing = [
    ['Affect / Effect', 'The new policy will ___ small borrowers positively.', 'Affect', 'Effect', 'Affect (v.) = प्रभाव डालना; Effect (n.) = परिणाम'],
    ['Principal / Principle', 'She is a woman of strong moral ___.', 'principles', 'principals', 'Principal = प्रधानाचार्य / मूलधन; Principle = सिद्धांत'],
    ['Stationary / Stationery', 'The bus remained ___ at the traffic signal.', 'stationary', 'stationery', 'Stationary = स्थिर; Stationery = लेखन सामग्री'],
    ['Compliment / Complement', 'Good teamwork will ___ individual talent.', 'complement', 'compliment', 'Complement = पूरक होना; Compliment = प्रशंसा'],
    ['Eminent / Imminent', 'An ___ economist chaired the monetary panel.', 'eminent', 'imminent', 'Eminent = प्रसिद्ध; Imminent = आसन्न / शीघ्र होने वाला'],
    ['Discreet / Discrete', 'Please be ___ when discussing confidential data.', 'discreet', 'discrete', 'Discreet = सतर्क/विवेकी; Discrete = अलग-अलग'],
    ['Elicit / Illicit', 'The survey aimed to ___ honest feedback from users.', 'elicit', 'illicit', 'Elicit = निकालना/प्राप्त करना; Illicit = अवैध'],
    ['Prescribe / Proscribe', 'The law will ___ misleading loan advertisements.', 'proscribe', 'prescribe', 'Proscribe = प्रतिबंधित करना; Prescribe = निर्धारित करना'],
    ['Allusion / Illusion', 'His speech made an ___ to a classical poem.', 'allusion', 'illusion', 'Allusion = अप्रत्यक्ष संकेत; Illusion = भ्रम'],
    ['Council / Counsel', 'The advisory ___ met to review the draft budget.', 'council', 'counsel', 'Council = परिषद; Counsel = सलाह / वकील'],
    ['Accept / Except', 'Everyone attended the meeting ___ the regional head.', 'except', 'accept', 'Accept = स्वीकार करना; Except = के अलावा'],
    ['Adapt / Adopt', 'Firms must quickly ___ to digital payment trends.', 'adapt', 'adopt', 'Adapt = अनुकूल बनाना; Adopt = अपनाना / गोद लेना'],
    ['Cite / Site', 'Always ___ official data in your report.', 'cite', 'site', 'Cite = उद्धृत करना; Site = स्थान'],
    ['Loose / Lose', 'Do not ___ focus during the last five minutes.', 'lose', 'loose', 'Lose = खोना/हारना; Loose = ढीला'],
    ['Ensure / Insure', 'Check the form twice to ___ accuracy.', 'ensure', 'insure', 'Ensure = सुनिश्चित करना; Insure = बीमा करना'],
  ];


  @override
  void initState() {
    super.initState();
    _q = _makeQ();
  }

  _EngQ _makeQ() {
    if (_tab == 0) {
      final r = _spellings[_rng.nextInt(_spellings.length)];
      final correct = r[0] as String;
      final wrongs = List<String>.from(r[1] as List);
      final opts = <String>[correct, ...wrongs]..shuffle(_rng);
      return _EngQ('Choose the CORRECTLY spelled word / सही स्पेलिंग चुनें:', opts, opts.indexOf(correct), 'Correct: $correct — ${r[2]}');
    } else if (_tab == 1) {
      final r = _confusing[_rng.nextInt(_confusing.length)];
      final opts = <String>[r[2], r[3]]..shuffle(_rng);
      return _EngQ('Confusing Pair (${r[0]}):\n${r[1]}', opts, opts.indexOf(r[2]), r[4]);
    } else {
      final r = EnglishDrillScreen.phrasalVerbs[_rng.nextInt(EnglishDrillScreen.phrasalVerbs.length)];
      final pool = <String>{r[1]};
      while (pool.length < 4) {
        pool.add(EnglishDrillScreen.phrasalVerbs[_rng.nextInt(EnglishDrillScreen.phrasalVerbs.length)][1]);
      }
      final opts = pool.toList()..shuffle(_rng);
      return _EngQ('Meaning of Phrasal Verb:\n“${r[0]}”', opts, opts.indexOf(r[1]), '${r[0]} = ${r[1]}\nEx: ${r[2]}');
    }
  }

  void _next() => setState(() {
        _picked = null;
        _q = _makeQ();
      });

  void _pick(int i) {
    if (_picked != null) return;
    setState(() {
      _picked = i;
      _tot++;
      if (i == _q.ci) {
        _ok++;
        XpStore.add(2);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['🔤 Spellings', '⚖️ Confusing Pairs', '🔗 Phrasal Verbs'];
    return Scaffold(
      appBar: AppBar(title: const Text('🔤 Spellings & Phrasal Verbs')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: List.generate(3, (i) => ChoiceChip(
              label: Text(labels[i]),
              selected: _tab == i,
              onSelected: (_) {
                _tab = i;
                _next();
              },
            )),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ChoiceChip(label: const Text('🎯 Quiz'), selected: !_listMode, onSelected: (_) => setState(() => _listMode = false)),
              const SizedBox(width: 8),
              ChoiceChip(label: const Text('📖 Revision List'), selected: _listMode, onSelected: (_) => setState(() => _listMode = true)),
              const Spacer(),
              if (!_listMode) Text('Score: $_ok/$_tot', style: TextStyle(color: AppC.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          if (_listMode) ..._buildList() else _buildQuiz(),
        ],
      ),
    );
  }

  List<Widget> _buildList() {
    if (_tab == 0) {
      return _spellings.map((r) => _listCard(r[0] as String, r[2] as String, null)).toList();
    } else if (_tab == 1) {
      return _confusing.map((r) => _listCard(r[0], r[4], null)).toList();
    } else {
      return EnglishDrillScreen.phrasalVerbs.map((r) => _listCard(r[0], r[1], r[2])).toList();
    }
  }

  Widget _listCard(String title, String sub, String? ex) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 3),
          Text(sub, style: TextStyle(color: AppC.text, fontSize: 12.5)),
          if (ex != null) ...[
            const SizedBox(height: 3),
            Text(ex, style: TextStyle(color: AppC.muted, fontSize: 12, fontStyle: FontStyle.italic)),
          ],
        ],
      ),
    );
  }

  Widget _buildQuiz() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_q.prompt, style: TextStyle(color: AppC.text, fontSize: 15, fontWeight: FontWeight.bold, height: 1.45)),
          const SizedBox(height: 12),
          ...List.generate(_q.opts.length, (i) {
            Color bg = AppC.card2;
            Color bd = AppC.line;
            if (_picked != null) {
              if (i == _q.ci) {
                bg = AppC.greenWash;
                bd = AppC.green;
              } else if (i == _picked) {
                bg = AppC.redWash;
                bd = AppC.red;
              }
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => _pick(i),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: bd)),
                  child: Text('${'ABCD'[i]}. ${_q.opts[i]}', style: TextStyle(color: AppC.text, fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
            );
          }),
          if (_picked != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppC.card2, borderRadius: BorderRadius.circular(10)),
              child: Text(
                '${_picked == _q.ci ? '✅ Correct!' : '❌ Incorrect'}\n${_q.exp}',
                style: TextStyle(color: AppC.text, fontSize: 12.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: _next, child: const Text('Next / अगला →')),
          ],
        ],
      ),
    );
  }
}
