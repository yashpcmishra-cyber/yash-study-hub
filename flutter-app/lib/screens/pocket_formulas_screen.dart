import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';
import '../services/firestore_service.dart';

/// 8-Tab Bilingual Pocket Formulas & Daily Revision Hub:
/// General Science, General Studies, Static GK, Current Affairs (+ live dailyCA),
/// Maths, Reasoning, English, Hindi — bina kisi exam naam ke, roz auto-rotating set.
class PocketFormulasScreen extends StatefulWidget {
  const PocketFormulasScreen({super.key});

  @override
  State<PocketFormulasScreen> createState() => _PocketFormulasScreenState();
}

class _PocketFormulasScreenState extends State<PocketFormulasScreen> {
  static const String _kLangPref = 'ysh_frm_lang';

  static const List<_FTab> _tabs = <_FTab>[
    _FTab('science', '🔬', 'General Science', 'सामान्य विज्ञान'),
    _FTab('gs', '🏛️', 'General Studies', 'सामान्य अध्ययन'),
    _FTab('static', '🌍', 'Static GK', 'स्टैटिक जीके'),
    _FTab('ca', '📰', 'Current Affairs', 'करेंट अफेयर्स'),
    _FTab('maths', '📐', 'Maths', 'गणित'),
    _FTab('reasoning', '🧩', 'Reasoning', 'रीजनिंग'),
    _FTab('english', '🔤', 'English', 'अंग्रेज़ी'),
    _FTab('hindi', '🇮🇳', 'Hindi', 'हिंदी'),
  ];

  String _tab = 'science';
  String _lang = 'both'; // both | hi | en
  bool _showAll = false;
  String _query = '';
  final _searchCtrl = TextEditingController();
  List<_FEntry> _liveCa = const <_FEntry>[];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _loadLiveCa();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getString(_kLangPref) ?? 'both';
      if (mounted && (l == 'both' || l == 'hi' || l == 'en')) {
        setState(() => _lang = l);
      }
    } catch (_) {}
  }

  Future<void> _setLang(String l) async {
    setState(() => _lang = l);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kLangPref, l);
    } catch (_) {}
  }

  Future<void> _loadLiveCa() async {
    try {
      final fs = FirestoreService();
      final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      for (var d = 0; d < 3; d++) {
        final dt = ist.subtract(Duration(days: d));
        final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final list = await fs.streamDailyCA(key).first.timeout(const Duration(seconds: 5));
        if (list.isNotEmpty) {
          if (!mounted) return;
          setState(() {
            _liveCa = list.take(12).map((x) => _FEntry(
              x.topic.toUpperCase(),
              x.topic,
              x.en,
              x.hi.isNotEmpty ? x.hi : x.en,
            )).toList();
          });
          return;
        }
      }
    } catch (_) {}
  }

  List<_FEntry> _dailySlice(List<_FEntry> pool) {
    if (_showAll || pool.length <= 10) return pool;
    final dayNum = DateTime.now().millisecondsSinceEpoch ~/ 86400000;
    final off = (dayNum * 7) % pool.length;
    return List<_FEntry>.generate(10, (i) => pool[(off + i) % pool.length]);
  }

  @override
  Widget build(BuildContext context) {
    final base = _bank[_tab] ?? _bank['science']!;
    final pool = _tab == 'ca' ? <_FEntry>[..._liveCa, ...base] : base;
    final q = _query.trim().toLowerCase();
    final shown = q.isNotEmpty
        ? pool.where((e) => e.matches(q)).toList()
        : _dailySlice(pool);

    return Scaffold(
      appBar: AppBar(title: const Text('Pocket Formulas / पॉकेट रिवीज़न')),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              itemCount: _tabs.length,
              itemBuilder: (context, i) {
                final t = _tabs[i];
                final on = _tab == t.key;
                return _chip('${t.emoji} ${_lang == 'hi' ? t.hi : t.en}', on, () {
                  setState(() {
                    _tab = t.key;
                    _query = '';
                    _searchCtrl.clear();
                  });
                });
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('Both', _lang == 'both', () => _setLang('both')),
                  _chip('हिंदी', _lang == 'hi', () => _setLang('hi')),
                  _chip('English', _lang == 'en', () => _setLang('en')),
                  const SizedBox(width: 6),
                  _chip('📅 Today’s Set', !_showAll, () => setState(() => _showAll = false)),
                  _chip('📚 All (${pool.length})', _showAll, () => setState(() => _showAll = true)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              style: TextStyle(color: AppC.text, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Search topic / विषय खोजें…',
                hintStyle: TextStyle(color: AppC.muted),
                prefixIcon: Icon(Icons.search, color: AppC.muted, size: 20),
                isDense: true,
                filled: true,
                fillColor: AppC.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(child: Text('Kuch nahi mila / कुछ नहीं मिला।', style: TextStyle(color: AppC.muted)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _entryCard(shown[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _entryCard(_FEntry e) {
    final titleEn = e.titleEn;
    final titleHi = e.titleHi;
    final bodyEn = e.bodyEn;
    final bodyHi = e.bodyHi;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppC.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _lang == 'hi'
                ? titleHi
                : _lang == 'en'
                    ? titleEn
                    : (titleEn == titleHi ? titleEn : '$titleEn  •  $titleHi'),
            style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 13.5),
          ),
          const SizedBox(height: 5),
          if (_lang != 'hi')
            Text(bodyEn, style: TextStyle(color: AppC.text, fontSize: 13, height: 1.4)),
          if (_lang == 'both' && bodyEn != bodyHi) const SizedBox(height: 4),
          if (_lang != 'en' && (_lang == 'hi' || bodyEn != bodyHi))
            Text(bodyHi, style: TextStyle(color: AppC.text70, fontSize: 13, height: 1.4)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: on ? AppC.gold : AppC.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? AppC.accent : AppC.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? AppC.onGold : AppC.text,
              fontWeight: on ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  static const Map<String, List<_FEntry>> _bank = <String, List<_FEntry>>{
    'science': <_FEntry>[
      _FEntry('SI Units (Core)', 'SI मात्रक (मुख्य)', 'Force: Newton | Work/Energy: Joule | Power: Watt | Pressure: Pascal | Frequency: Hertz | Resistance: Ohm', 'बल: न्यूटन | कार्य/ऊर्जा: जूल | शक्ति: वाट | दाब: पास्कल | आवृत्ति: हर्ट्ज़ | प्रतिरोध: ओम'),
      _FEntry('Newton’s Laws of Motion', 'न्यूटन के गति के नियम', '1st: Inertia (seatbelt) | 2nd: F = ma | 3rd: Equal & opposite reaction (rocket)', 'प्रथम: जड़त्व | द्वितीय: F = ma (संवेग परिवर्तन की दर) | तृतीय: क्रिया-प्रतिक्रिया (रॉकेट)'),
      _FEntry('Mirrors & Lenses', 'दर्पण एवं लेंस', 'Concave mirror: headlights | Convex mirror: rear-view | Myopia: Concave lens | Hypermetropia: Convex lens', 'अवतल दर्पण: हेडलाइट | उत्तल दर्पण: साइड मिरर | निकट दृष्टि दोष: अवतल लेंस | दूर दृष्टि दोष: उत्तल लेंस'),
      _FEntry('Electricity & Ohm’s Law', 'विद्युत एवं ओम का नियम', 'V = IR | Power P = VI = I²R = V²/R | Series: R = R₁+R₂ | Parallel: 1/R = 1/R₁+1/R₂ | Fuse: Sn + Pb', 'V = IR | शक्ति P = VI = I²R | श्रेणीक्रम: R = R₁+R₂ | समांतरक्रम: 1/R = 1/R₁+1/R₂ | फ्यूज़: टिन + सीसा'),
      _FEntry('Sound & Waves', 'ध्वनि एवं तरंगें', 'Sound is longitudinal mechanical wave; fastest in solids, zero in vacuum | Audible: 20 Hz–20 kHz | Echo min dist: 17.2 m', 'ध्वनि अनुदैर्ध्य यांत्रिक तरंग है; ठोस में सर्वाधिक, निर्वात में शून्य | श्रव्य सीमा: 20 Hz–20 kHz | प्रतिध्वनि: 17.2 मी.'),
      _FEntry('Work, Energy & Power', 'कार्य, ऊर्जा एवं शक्ति', 'Kinetic Energy = ½mv² | Potential Energy = mgh | 1 Horsepower = 746 W | 1 kWh = 3.6 × 10⁶ J', 'गतिज ऊर्जा = ½mv² | स्थितिज ऊर्जा = mgh | 1 अश्वशक्ति = 746 वाट | 1 kWh = 3.6 × 10⁶ जूल'),
      _FEntry('Gravitation & Satellites', 'गुरुत्वाकर्षण एवं उपग्रह', 'g = 9.8 m/s² (max at poles, 0 at centre) | Escape velocity (Earth): 11.2 km/s | Geostationary period: 24 hrs', 'g = 9.8 m/s² (ध्रुवों पर अधिकतम, केंद्र पर शून्य) | पलायन वेग: 11.2 किमी/से. | भू-स्थिर आवर्तकाल: 24 घंटे'),
      _FEntry('pH Scale & Everyday pH', 'pH मान (दैनिक जीवन)', 'Acid < 7 | Neutral = 7 | Base > 7 | Gastric juice: 1.2 | Lemon: 2.2 | Milk: 6.5 | Blood: 7.4 | Baking soda: 8.3', 'अम्ल < 7 | उदासीन = 7 | क्षार > 7 | जठर रस: 1.2 | नींबू: 2.2 | दूध: 6.5 | रक्त: 7.4 | बेकिंग सोडा: 8.3'),
      _FEntry('Common Chemical Formulas', 'सामान्य रासायनिक सूत्र', 'Washing Soda: Na₂CO₃·10H₂O | Baking Soda: NaHCO₃ | Bleaching Powder: CaOCl₂ | Plaster of Paris: CaSO₄·½H₂O | Laughing Gas: N₂O', 'धावन सोडा: Na₂CO₃·10H₂O | बेकिंग सोडा: NaHCO₃ | विरंजक चूर्ण: CaOCl₂ | प्लास्टर ऑफ पेरिस: CaSO₄·½H₂O | लाफिंग गैस: N₂O'),
      _FEntry('Natural Acids', 'प्राकृतिक अम्ल', 'Vinegar: Acetic | Lemon: Citric | Tamarind: Tartaric | Curd: Lactic | Ant sting: Formic | Tomato: Oxalic', 'सिरका: एसिटिक | नींबू: साइट्रिक | इमली: टार्टरिक | दही: लैक्टिक | चींटी डंक: फॉर्मिक | टमाटर: ऑक्सैलिक'),
      _FEntry('Important Alloys', 'प्रमुख मिश्रधातुएँ', 'Brass: Cu+Zn | Bronze: Cu+Sn | Solder: Pb+Sn | Stainless Steel: Fe+Cr+Ni+C | German Silver: Cu+Zn+Ni (0% Ag)', 'पीतल: ताँबा+जस्ता | काँसा: ताँबा+टिन | सोल्डर: सीसा+टिन | स्टेनलेस स्टील: Fe+Cr+Ni+C | जर्मन सिल्वर: Cu+Zn+Ni'),
      _FEntry('Metals & Ores', 'धातु एवं प्रमुख अयस्क', 'Aluminium: Bauxite | Iron: Haematite, Magnetite | Mercury: Cinnabar | Lead: Galena | Uranium: Pitchblende', 'एल्युमिनियम: बॉक्साइट | लोहा: हेमेटाइट, मैग्नेटाइट | पारा: सिनेबार | सीसा: गैलेना | यूरेनियम: पिचब्लेंड'),
      _FEntry('Periodic Table Facts', 'आवर्त सारणी के तथ्य', 'Modern Periodic Table (Moseley): 18 groups, 7 periods | Lightest metal: Li | Liquid metal: Hg | Liquid non-metal: Br', 'आधुनिक आवर्त सारणी (मोसले): 18 वर्ग, 7 आवर्त | सबसे हल्की धातु: लिथियम | द्रव धातु: पारा | द्रव अधातु: ब्रोमीन'),
      _FEntry('Vitamins & Deficiencies', 'विटामिन एवं कमी से रोग', 'A (Retinol): Night blindness | B1 (Thiamine): Beri-beri | C (Ascorbic): Scurvy | D (Calciferol): Rickets | K: Blood clotting', 'A (रेटिनॉल): रतौंधी | B1 (थायमिन): बेरी-बेरी | C (एस्कॉर्बिक): स्कर्वी | D (कैल्सीफेरोल): रिकेट्स | K: थक्का न जमना'),
      _FEntry('Human Blood & Heart', 'मानव रक्त एवं हृदय', 'Universal Donor: O− | Universal Recipient: AB+ | Normal BP: 120/80 mmHg | Heart chambers: 4 | RBC lifespan: 120 days', 'सर्वदाता: O− | सर्वग्राही: AB+ | सामान्य रक्तचाप: 120/80 mmHg | हृदय कक्ष: 4 | RBC जीवनकाल: 120 दिन'),
      _FEntry('Cell Organelles', 'कोशिकांग एवं कार्य', 'Mitochondria: Powerhouse (ATP) | Ribosome: Protein factory | Lysosome: Suicide bag | Chloroplast: Kitchen of plant cell', 'माइटोकॉन्ड्रिया: ऊर्जा गृह (ATP) | राइबोसोम: प्रोटीन फैक्ट्री | लाइसोसोम: आत्महत्या की थैली | क्लोरोप्लास्ट: पादप रसोईघर'),
      _FEntry('Endocrine Glands & Hormones', 'अंतःस्रावी ग्रंथियाँ व हार्मोन', 'Pituitary: Master gland | Insulin (Pancreas): Blood sugar | Adrenaline: Fight-or-flight | Thyroxine: Iodine (Goitre prevention)', 'पीयूष: मास्टर ग्रंथि | इंसुलिन (अग्न्याशय): शुगर नियंत्रण | एड्रेनालाइन: लड़ो या उड़ो | थायरोक्सिन: आयोडीन'),
      _FEntry('Bacterial vs Viral Diseases', 'जीवाणु बनाम विषाणु रोग', 'Bacterial: TB, Typhoid, Cholera, Tetanus | Viral: Polio, Dengue, Rabies, Measles, AIDS | Protozoan: Malaria (Plasmodium)', 'जीवाणु: टीबी, टाइफाइड, हैजा, टिटनेस | विषाणु: पोलियो, डेंगू, रेबीज़, खसरा, एड्स | प्रोटोजोआ: मलेरिया'),
      _FEntry('Plant Physiology', 'पादप कार्यिकी', 'Xylem: Water & minerals | Phloem: Food transport | Photosynthesis: CO₂ + H₂O → Glucose + O₂ (Chlorophyll + Sunlight)', 'जाइलम: जल परिवहन | फ्लोएम: भोजन परिवहन | प्रकाश संश्लेषण: क्लोरोफिल व सूर्य के प्रकाश में ग्लूकोज़ व O₂ निर्माण'),
      _FEntry('Scientific Instruments', 'वैज्ञानिक यंत्र एवं उपयोग', 'Barometer: Pressure | Hygrometer: Humidity | Seismograph: Earthquake | Lactometer: Milk purity | Anemometer: Wind speed', 'बैरोमीटर: वायुमंडलीय दाब | हाइग्रोमीटर: आर्द्रता | सिस्मोग्राफ: भूकंप | लैक्टोमीटर: दूध की शुद्धता | एनीमोमीटर: पवन वेग'),
    ],
    'gs': <_FEntry>[
      _FEntry('Indus Valley Civilization', 'सिंधु घाटी सभ्यता', 'Harappa (Ravi, 1921) | Mohenjodaro (Indus, Great Bath) | Lothal (Dockyard, Gujarat) | Kalibangan (Ploughed field)', 'हड़प्पा (रावी, 1921) | मोहनजोदड़ो (सिंधु, विशाल स्नानागार) | लोथल (बंदरगाह, गुजरात) | कालीबंगा (जुते हुए खेत)'),
      _FEntry('Vedic Period', 'वैदिक काल', '4 Vedas: Rig (hymns, Gayatri Mantra), Yajur (rituals), Sama (music), Atharva (medicine) | Satyameva Jayate: Mundaka Upanishad', '4 वेद: ऋग्वेद (गायत्री मंत्र), यजुर्वेद (यज्ञ), सामवेद (संगीत), अथर्ववेद (औषधि) | सत्यमेव जयते: मुण्डकोपनिषद'),
      _FEntry('Buddhism & Jainism', 'बौद्ध एवं जैन धर्म', 'Buddha: Birth Lumbini, Enlightenment Bodh Gaya, 1st Sermon Sarnath, Nirvana Kushinagar | Mahavira: 24th Tirthankara', 'बुद्ध: जन्म लुंबिनी, ज्ञान बोधगया, प्रथम उपदेश सारनाथ, निर्वाण कुशीनगर | महावीर: 24वें तीर्थंकर'),
      _FEntry('Maurya & Gupta Empires', 'मौर्य एवं गुप्त साम्राज्य', 'Chandragupta Maurya (Arthashastra) | Ashoka: Kalinga War 261 BCE | Gupta Golden Age: Samudragupta, Aryabhata, Kalidasa', 'चंद्रगुप्त मौर्य (अर्थशास्त्र) | अशोक: कलिंग युद्ध 261 ई.पू. | गुप्त स्वर्ण युग: समुद्रगुप्त, आर्यभट्ट, कालिदास'),
      _FEntry('Delhi Sultanate & Mughals', 'दिल्ली सल्तनत एवं मुगल काल', '5 Dynasties: Slave, Khilji, Tughlaq, Sayyid, Lodi | Panipat Wars: 1526 (Babur), 1556 (Akbar), 1761 (Maratha-Abdali)', 'सल्तनत वंश: गुलाम, खिलजी, तुगलक, सैयद, लोदी | पानीपत युद्ध: 1526 (बाबर), 1556 (अकबर), 1761 (मराठा-अब्दाली)'),
      _FEntry('Revolt of 1857', '1857 का प्रथम स्वतंत्रता संग्राम', 'Started 10 May 1857 (Meerut) | Delhi: Bahadur Shah II | Kanpur: Nana Saheb | Jhansi: Rani Lakshmibai | Lucknow: Begum Hazrat Mahal', 'प्रारंभ: 10 मई 1857 (मेरठ) | दिल्ली: बहादुर शाह II | कानपुर: नाना साहेब | झांसी: रानी लक्ष्मीबाई | लखनऊ: बेगम हज़रत महल'),
      _FEntry('National Movement (1885–1920)', 'भारतीय राष्ट्रीय आंदोलन (1885–1920)', 'INC 1885 (A.O. Hume, W.C. Bonnerjee) | Bengal Partition 1905 | Champaran 1917 | Jallianwala Bagh 13 Apr 1919 | Non-Cooperation 1920', 'कांग्रेस 1885 | बंगाल विभाजन 1905 | चंपारण 1917 | जलियांवाला बाग 13 अप्रैल 1919 | असहयोग आंदोलन 1920'),
      _FEntry('Freedom Struggle (1930–1947)', 'स्वतंत्रता संग्राम (1930–1947)', 'Dandi March 1930 | Gandhi-Irwin Pact 1931 | Govt of India Act 1935 | Quit India 8 Aug 1942 | INA (Subhash Chandra Bose)', 'दांडी मार्च 1930 | गांधी-इरविन समझौता 1931 | भारत शासन अधिनियम 1935 | भारत छोड़ो 8 अगस्त 1942 | आज़ाद हिंद फौज'),
      _FEntry('Fundamental Rights (Art. 12–35)', 'मौलिक अधिकार (अनु. 12–35)', 'Equality (14–18, Art. 17 Untouchability) | Freedom (19–22, Art. 21 Life) | Exploitation (23–24) | Religion (25–28) | Remedies (Art. 32)', 'समानता (14–18, अनु. 17 अस्पृश्यता) | स्वतंत्रता (19–22, अनु. 21 जीवन) | शोषण विरुद्ध (23–24) | संवैधानिक उपचार (अनु. 32)'),
      _FEntry('DPSP & Fundamental Duties', 'नीति निर्देशक तत्व व मूल कर्तव्य', 'DPSP (Part IV, Ireland): Art. 40 Panchayats, Art. 44 UCC | Duties (Part IV-A, Art. 51A, USSR): 42nd Amendment (11 duties)', 'नीति निर्देशक तत्व (भाग IV, आयरलैंड): अनु. 40 पंचायत, अनु. 44 UCC | मूल कर्तव्य (भाग IV-A, अनु. 51A): कुल 11'),
      _FEntry('Parliament & President', 'संसद एवं राष्ट्रपति', 'President (Art. 52, min 35 yrs, Impeachment Art. 61) | Parliament = President + RS (min 30) + LS (min 25) | Money Bill: Art. 110', 'राष्ट्रपति (अनु. 52, आयु 35, महाभियोग अनु. 61) | संसद = राष्ट्रपति + राज्यसभा + लोकसभा | धन विधेयक: अनु. 110'),
      _FEntry('Judiciary & Constitutional Bodies', 'न्यायपालिका व संवैधानिक निकाय', 'Supreme Court (Art. 124) | High Court (Art. 214) | CAG (Art. 148) | Election Commission (Art. 324) | Finance Commission (Art. 280)', 'सर्वोच्च न्यायालय (अनु. 124) | उच्च न्यायालय (अनु. 214) | CAG (अनु. 148) | निर्वाचन आयोग (अनु. 324) | वित्त आयोग (अनु. 280)'),
      _FEntry('Emergency & Amendments', 'आपातकाल एवं संविधान संशोधन', 'Art. 352: National | Art. 356: President’s Rule | Art. 360: Financial | Art. 368: Amendment | 73rd: Panchayati Raj | 101st: GST', 'अनु. 352: राष्ट्रीय आपात | अनु. 356: राष्ट्रपति शासन | अनु. 360: वित्तीय | अनु. 368: संशोधन | 73वाँ: पंचायती राज | 101वाँ: GST'),
      _FEntry('Indian Rivers & Drainage', 'भारत की नदियाँ एवं अपवाह तंत्र', 'Himalayan: Indus, Ganga (2525 km), Brahmaputra | East-flowing: Godavari, Krishna, Kaveri | West-flowing: Narmada, Tapi', 'हिमालयी: सिंधु, गंगा (2525 किमी), ब्रह्मपुत्र | पूर्ववाहिनी: गोदावरी, कृष्णा, कावेरी | पश्चिमवाहिनी: नर्मदा, तापी'),
      _FEntry('Mountain Passes & Peaks', 'प्रमुख दर्रे एवं पर्वत शिखर', 'Zoji La & Banihal (J&K) | Rohtang & Shipki La (HP) | Nathu La (Sikkim) | Highest in South India: Anamudi', 'ज़ोजिला व बनिहाल (J&K) | रोहतांग व शिपकीला (HP) | नाथुला (सिक्किम) | दक्षिण भारत की सर्वोच्च चोटी: अनामुडी'),
      _FEntry('Soils & Climate of India', 'भारत की मिट्टियाँ एवं जलवायु', 'Alluvial (most fertile) | Black/Regur (Cotton) | Laterite (Tea/Coffee) | IST = GMT + 5:30 (82.5°E Mirzapur) | Tropic of Cancer: 8 states', 'जलोढ़ (सर्वाधिक उपजाऊ) | काली/रेगुर (कपास) | लैटेराइट (चाय/कॉफी) | IST = 82.5°E मिर्ज़ापुर | कर्क रेखा: 8 राज्य'),
      _FEntry('Atmosphere & Earth Layers', 'वायुमंडल एवं पृथ्वी की परतें', 'Troposphere (weather) → Stratosphere (Ozone) → Mesosphere (meteors) → Thermosphere (Ionosphere) → Exosphere', 'क्षोभमंडल (मौसम) → समतापमंडल (ओज़ोन परत) → मध्यमंडल → आयनमंडल (रेडियो तरंगें) → बहिर्मंडल'),
      _FEntry('Five-Year Plans & NITI Aayog', 'पंचवर्षीय योजनाएँ व नीति आयोग', '1st Plan (Agriculture, Harrod-Domar) | 2nd (Industry, Mahalanobis) | 12th (2012–17) | NITI Aayog: 1 Jan 2015', 'प्रथम योजना (कृषि) | द्वितीय (महालनोबिस, उद्योग) | 12वीं (2012–17) | नीति आयोग स्थापना: 1 जनवरी 2015'),
      _FEntry('Revolutions & 1991 Reforms', 'प्रमुख क्रांतियाँ व 1991 सुधार', 'Green: Grains (M.S. Swaminathan) | White: Milk (Verghese Kurien) | Blue: Fisheries | 1991 LPG Reforms', 'हरित: खाद्यान्न (स्वामीनाथन) | श्वेत: दूध (वर्गीज कुरियन) | नीली: मत्स्य | 1991 LPG सुधार: उदारीकरण, निजीकरण, वैश्वीकरण'),
      _FEntry('RBI, GDP & GST', 'RBI, GDP एवं कर प्रणाली', 'RBI est. 1 Apr 1935, nationalised 1949 | Repo Rate, CRR, SLR | Direct: Income Tax | Indirect: GST (1 July 2017)', 'RBI स्थापना: 1 अप्रैल 1935, राष्ट्रीयकरण 1949 | प्रत्यक्ष कर: आयकर | अप्रत्यक्ष कर: GST (1 जुलाई 2017)'),
    ],
    'static': <_FEntry>[
      _FEntry('8 Classical Dances of India', 'भारत के 8 शास्त्रीय नृत्य', 'Bharatanatyam (TN), Kathak (UP), Kathakali & Mohiniyattam (Kerala), Kuchipudi (AP), Odissi (Odisha), Manipuri, Sattriya (Assam)', 'भरतनाट्यम (तमिलनाडु), कथक (UP), कथकली व मोहिनीअट्टम (केरल), कुचिपुड़ी (AP), ओडिसी, मणिपुरी, सत्रिया (असम)'),
      _FEntry('Famous Folk Dances', 'प्रमुख लोक नृत्य', 'Bihu (Assam), Garba (Gujarat), Ghoomar/Kalbelia (Rajasthan), Bhangra (Punjab), Lavani (Maharashtra), Chhau (Jharkhand)', 'बिहू (असम), गरबा (गुजरात), घूमर/कालबेलिया (राजस्थान), भांगड़ा (पंजाब), लावणी (महाराष्ट्र), छऊ (झारखंड/ओडिशा)'),
      _FEntry('Major National Parks', 'प्रमुख राष्ट्रीय उद्यान', 'Jim Corbett (UK, 1st 1936), Kaziranga (Assam, Rhino), Gir (Gujarat, Lion), Kanha (MP), Sundarbans (WB), Keibul Lamjao (Manipur)', 'जिम कॉर्बेट (उत्तराखंड), काजीरंगा (असम, गैंडा), गिर (गुजरात, शेर), कान्हा (MP), केबुल लामजाओ (मणिपुर, तैरता उद्यान)'),
      _FEntry('Major Dams of India', 'भारत के प्रमुख बाँध', 'Tehri (Bhagirathi, UK — highest) | Hirakud (Mahanadi, Odisha — longest) | Bhakra Nangal (Sutlej) | Sardar Sarovar (Narmada)', 'टिहरी (भागीरथी, सबसे ऊँचा) | हीराकुंड (महानदी, सबसे लंबा) | भाखड़ा नांगल (सतलुज) | सरदार सरोवर (नर्मदा)'),
      _FEntry('World Organisations & HQs', 'विश्व संगठन एवं मुख्यालय', 'UN (New York) | WHO, WTO, ILO (Geneva) | UNESCO (Paris) | IMF & World Bank (Washington DC) | ICJ (The Hague) | ADB (Manila)', 'UN (न्यूयॉर्क) | WHO, WTO, ILO (जिनेवा) | UNESCO (पेरिस) | IMF व विश्व बैंक (वाशिंगटन) | ICJ (हेग) | ADB (मनीला)'),
      _FEntry('Neighbouring Borders', 'भारत के पड़ोसी देश व सीमाएँ', 'Longest: Bangladesh (4096 km) | Shortest: Afghanistan (106 km) | Radcliffe: India-Pak | McMahon: India-China', 'सबसे लंबी सीमा: बांग्लादेश (4096 किमी) | सबसे छोटी: अफ़ग़ानिस्तान (106 किमी) | रेडक्लिफ: भारत-पाक | मैकमोहन: भारत-चीन'),
      _FEntry('Research Institutes', 'प्रमुख भारतीय अनुसंधान संस्थान', 'ISRO (Bengaluru) | DRDO (New Delhi) | BARC (Mumbai) | Forest Research (Dehradun) | Central Rice (Cuttack)', 'ISRO (बेंगलुरु) | DRDO (नई दिल्ली) | BARC (मुंबई) | वन अनुसंधान संस्थान (देहरादून) | केंद्रीय चावल संस्थान (कटक)'),
      _FEntry('Important National Days', 'प्रमुख राष्ट्रीय दिवस', '12 Jan: Youth Day | 25 Jan: Voters’ Day | 28 Feb: Science Day | 24 Apr: Panchayati Raj | 29 Aug: Sports Day | 26 Nov: Constitution Day', '12 जन.: युवा दिवस | 25 जन.: मतदाता दिवस | 28 फर.: विज्ञान दिवस | 24 अप्रै.: पंचायती राज | 29 अग.: खेल दिवस | 26 नवं.: संविधान दिवस'),
      _FEntry('Important International Days', 'प्रमुख अंतर्राष्ट्रीय दिवस', '22 Mar: Water | 7 Apr: Health | 22 Apr: Earth | 5 Jun: Environment | 21 Jun: Yoga | 16 Sep: Ozone | 10 Dec: Human Rights', '22 मार्च: जल | 7 अप्रै.: स्वास्थ्य | 22 अप्रै.: पृथ्वी | 5 जून: पर्यावरण | 21 जून: योग | 16 सितं.: ओज़ोन | 10 दिसं.: मानवाधिकार'),
      _FEntry('UNESCO Heritage Sites', 'यूनेस्को विश्व धरोहर स्थल', 'Ajanta & Ellora (MH), Taj Mahal (UP), Konark Sun Temple (OD), Hampi (KA), Khajuraho (MP), Dholavira (GJ)', 'अजंता-एलोरा (महाराष्ट्र), ताजमहल (UP), कोणार्क सूर्य मंदिर (ओडिशा), हम्पी (कर्नाटक), खजुराहो (MP), धोलावीरा (गुजरात)'),
      _FEntry('Famous Books & Authors', 'प्रमुख पुस्तकें एवं लेखक', 'Discovery of India (Nehru) | My Experiments with Truth (Gandhi) | Gitanjali (Tagore) | Arthashastra (Kautilya) | Wings of Fire (Kalam)', 'डिस्कवरी ऑफ इंडिया (नेहरू) | सत्य के प्रयोग (गांधी) | गीतांजलि (टैगोर) | अर्थशास्त्र (कौटिल्य) | विंग्स ऑफ फायर (कलाम)'),
      _FEntry('Major Awards & Fields', 'प्रमुख पुरस्कार एवं क्षेत्र', 'Bharat Ratna (Highest civilian) | Dadasaheb Phalke (Cinema) | Jnanpith (Literature) | Dronacharya (Coaches) | Pulitzer (Journalism)', 'भारत रत्न (सर्वोच्च नागरिक) | दादासाहेब फाल्के (सिनेमा) | ज्ञानपीठ (साहित्य) | द्रोणाचार्य (खेल प्रशिक्षक) | पुलित्ज़र (पत्रकारिता)'),
      _FEntry('Sports Trophies & Cups', 'प्रमुख खेल कप एवं ट्रॉफी', 'Cricket: Ranji, Irani | Football: Durand, Santosh | Hockey: Aga Khan, Azlan Shah | Badminton: Thomas (Men), Uber (Women)', 'क्रिकेट: रणजी, ईरानी | फुटबॉल: डूरंड, संतोष | हॉकी: आगा खाँ, अज़लान शाह | बैडमिंटन: थॉमस कप (पुरुष), उबेर कप (महिला)'),
      _FEntry('Countries, Capitals & Currencies', 'देश, राजधानियाँ एवं मुद्राएँ', 'Japan: Tokyo (Yen) | Bangladesh: Dhaka (Taka) | Bhutan: Thimphu (Ngultrum) | Thailand: Bangkok (Baht) | Russia: Moscow (Ruble)', 'जापान: टोक्यो (येन) | बांग्लादेश: ढाका (टका) | भूटान: थिम्पू (न्गुल्ट्रम) | थाईलैंड: बैंकॉक (बाहत) | रूस: मॉस्को (रूबल)'),
      _FEntry('Rivers & Cities on Banks', 'नदियों के किनारे बसे शहर', 'Ayodhya: Saryu | Lucknow: Gomti | Varanasi/Kanpur/Patna: Ganga | Surat: Tapi | Hyderabad: Musi | Kolkata: Hooghly | Ujjain: Shipra', 'अयोध्या: सरयू | लखनऊ: गोमती | वाराणसी/कानपुर/पटना: गंगा | सूरत: तापी | हैदराबाद: मूसी | कोलकाता: हुगली | उज्जैन: शिप्रा'),
      _FEntry('Computer Basics & Shortcuts', 'कंप्यूटर सामान्य ज्ञान व शॉर्टकट', 'CPU = ALU + CU | RAM (Volatile), ROM (Non-volatile) | HTTP (80), HTTPS (443) | Ctrl+C/V/X/Z | F5 (Refresh)', 'CPU = ALU + CU | RAM (अस्थायी), ROM (स्थायी) | Ctrl+C/V/X/Z | F5 (रिफ्रेश) | WWW के जनक: टिम बर्नर्स-ली'),
    ],
    'ca': <_FEntry>[
      _FEntry('Flagship Welfare Schemes', 'प्रमुख सरकारी योजनाएँ', 'PM-KISAN (₹6000/yr) | Ayushman Bharat (₹5 lakh cover) | PM Jan Dhan | Jal Jeevan Mission | PM Surya Ghar (Rooftop solar)', 'PM-KISAN (₹6000/वर्ष) | आयुष्मान भारत (₹5 लाख बीमा) | जन धन योजना | जल जीवन मिशन | PM सूर्य घर (मुफ्त बिजली सोलर)'),
      _FEntry('India’s Space Milestones', 'भारत के अंतरिक्ष मिशन', 'Chandrayaan-3 (Shiv Shakti Point) | Aditya-L1 (Sun L1 point) | Gaganyaan (Human spaceflight) | NISAR (ISRO-NASA)', 'चंद्रयान-3 (शिव शक्ति पॉइंट) | आदित्य-L1 (सूर्य मिशन) | गगनयान (मानव अंतरिक्ष मिशन) | निसार (ISRO-NASA)'),
      _FEntry('Defence & Exercises', 'प्रमुख युद्धाभ्यास एवं रक्षा', 'Yudh Abhyas (USA) | Shakti/Varuna/Garuda (France) | Surya Kiran (Nepal) | Dharma Guardian (Japan) | Malabar (Quad)', 'युद्ध अभ्यास (USA) | शक्ति/वरुण/गरुड़ (फ्रांस) | सूर्य किरण (नेपाल) | धर्म गार्जियन (जापान) | मालाबार (क्वाड देश)'),
      _FEntry('Global Groupings', 'प्रमुख अंतर्राष्ट्रीय समूह', 'G20 (incl. African Union) | BRICS | SCO (HQ Beijing) | QUAD (India, USA, Japan, Australia) | ASEAN (Jakarta)', 'G20 (अफ्रीकी संघ शामिल) | BRICS | SCO (मुख्यालय बीजिंग) | क्वाड (भारत, USA, जापान, ऑस्ट्रेलिया) | आसियान (जकार्ता)'),
      _FEntry('Digital Public Infrastructure', 'डिजिटल पब्लिक इन्फ्रास्ट्रक्चर', 'UPI (NPCI) | ONDC (Open e-commerce) | DigiLocker | Aadhaar | BHASHINI (AI language translation)', 'UPI (NPCI, वैश्विक स्तर पर लोकप्रिय) | ONDC | डिजिलॉकर | आधार | भाषिणी (AI भारतीय भाषा अनुवाद)'),
      _FEntry('Environment & Climate Targets', 'पर्यावरण एवं जलवायु लक्ष्य', 'India Net-Zero: 2070 | 500 GW non-fossil by 2030 | Project Tiger (1973) | International Solar Alliance (Gurugram)', 'भारत नेट-ज़ीरो लक्ष्य: 2070 | 2030 तक 500 GW नवीकरणीय ऊर्जा | प्रोजेक्ट टाइगर (1973) | अंतर्राष्ट्रीय सौर गठबंधन (गुरुग्राम)'),
      _FEntry('Global Reports & Publishers', 'प्रमुख वैश्विक सूचकांक व जारीकर्ता', 'Human Development Index (UNDP) | Global Hunger Index | World Press Freedom (RSF) | Global Innovation Index (WIPO)', 'मानव विकास सूचकांक (UNDP) | ग्लोबल हंगर इंडेक्स | विश्व प्रेस स्वतंत्रता (RSF) | ग्लोबल इनोवेशन इंडेक्स (WIPO)'),
      _FEntry('Transport & Infrastructure', 'परिवहन एवं बुनियादी ढाँचा', 'Vande Bharat Express | PM Gati Shakti (Multimodal logistics) | Bharatmala (Highways) | Sagarmala (Ports) | UDAN', 'वंदे भारत एक्सप्रेस | PM गति शक्ति | भारतमाला (राजमार्ग) | सागरमाला (बंदरगाह) | उड़ान (क्षेत्रीय हवाई संपर्क)'),
    ],
    'maths': <_FEntry>[
      _FEntry('Percentage ↔ Fraction Table', 'प्रतिशत ↔ भिन्न तालिका', '1/2=50%, 1/3=33.33%, 1/4=25%, 1/5=20%, 1/6=16.67%, 1/7=14.28%, 1/8=12.5%, 1/9=11.11%, 1/11=9.09%, 1/12=8.33%', '1/2=50%, 1/3=33.33%, 1/4=25%, 1/5=20%, 1/6=16.67%, 1/7=14.28%, 1/8=12.5%, 1/9=11.11%, 1/12=8.33%'),
      _FEntry('Successive % Change', 'क्रमिक प्रतिशत परिवर्तन', 'Net % = a + b + (ab / 100) | If +x% then −x%: always loss of (x² / 100)%', 'शुद्ध % = a + b + (ab / 100) | यदि +x% फिर −x% हो तो सदैव (x² / 100)% की हानि'),
      _FEntry('Profit, Loss & Discount', 'लाभ, हानि एवं बट्टा', 'Profit% = (P/CP)×100 | Discount% = (D/MP)×100 | CP / MP = (100 − D%) / (100 + P%)', 'लाभ% = (लाभ/क्रय मूल्य)×100 | बट्टा% = (बट्टा/अंकित मूल्य)×100 | क्रय/अंकित = (100−D)/(100+P)'),
      _FEntry('Simple & Compound Interest', 'साधारण एवं चक्रवृद्धि ब्याज', 'SI = PRT/100 | CI: A = P(1+R/100)ⁿ | 2 yrs diff: P(R/100)² | 3 yrs diff: P(R/100)²(3 + R/100)', 'SI = PRT/100 | 2 वर्ष अंतर: CI − SI = P(R/100)² | 3 वर्ष अंतर: P(R/100)²(3 + R/100)'),
      _FEntry('Divisibility Rules', 'विभाज्यता के नियम', '3 & 9: Digit sum | 4: Last 2 digits | 8: Last 3 digits | 11: Alt. digit sum diff is 0 or 11k', '3 व 9: अंकों का योग | 4: अंतिम 2 अंक | 8: अंतिम 3 अंक | 11: एकांतर अंकों के योग का अंतर 0 या 11 का गुणज'),
      _FEntry('HCF & LCM Formula', 'म.स.प. एवं ल.स.प.', 'HCF × LCM = First × Second | Fractions: LCM = LCM(Num)/HCF(Den) | HCF = HCF(Num)/LCM(Den)', 'म.स. × ल.स. = पहली संख्या × दूसरी संख्या | भिन्न का ल.स. = अंश का ल.स. / हर का म.स.'),
      _FEntry('Time & Work / Pipes', 'समय और कार्य / नल-टंकी', 'Work = Efficiency × Time | M₁D₁H₁ / W₁ = M₂D₂H₂ / W₂ | Together: (xy)/(x+y) days', 'कार्य = क्षमता × समय | M₁D₁H₁/W₁ = M₂D₂H₂/W₂ | दोनों मिलकर: (xy)/(x+y) दिन'),
      _FEntry('Speed, Time, Train & Boat', 'चाल, समय, ट्रेन एवं नाव', 'Avg Speed (equal dist) = 2xy/(x+y) | km/h → m/s: × 5/18 | Boat: Still = (D+U)/2, Stream = (D−U)/2', 'औसत चाल (समान दूरी) = 2xy/(x+y) | किमी/घं → मी/से: × 5/18 | शांत जल = (D+U)/2, धारा = (D−U)/2'),
      _FEntry('Ratio, Partnership & Mixture', 'अनुपात, साझेदारी व मिश्रण', 'Profit share ∝ Capital × Time | Alligation: (Dearer − Mean) : (Mean − Cheaper)', 'लाभ अनुपात = पूँजी × समय | मिश्रण नियम: (महँगा − औसत) : (औसत − सस्ता)'),
      _FEntry('Average Shortcuts', 'औसत के सूत्र', 'Avg of 1 to n = (n+1)/2 | Sum of squares = n(n+1)(2n+1)/6 | Sum of cubes = [n(n+1)/2]²', '1 से n तक औसत = (n+1)/2 | वर्गों का योग = n(n+1)(2n+1)/6 | घनों का योग = [n(n+1)/2]²'),
      _FEntry('Algebra Identities', 'बीजगणित सर्वसमिकाएँ', '(a+b)²=a²+b²+2ab | a²−b²=(a+b)(a−b) | If x+1/x=k → x²+1/x²=k²−2, x³+1/x³=k³−3k | a+b+c=0 → a³+b³+c³=3abc', 'यदि x+1/x=k तो x²+1/x²=k²−2 व x³+1/x³=k³−3k | यदि a+b+c=0 तो a³+b³+c³=3abc'),
      _FEntry('Surds & Indices', 'घातांक एवं करणी', 'aᵐ × aⁿ = aᵐ⁺ⁿ | (aᵐ)ⁿ = aᵐⁿ | a⁰ = 1 | √(n(n+1) + √(…)) = (n+1)', 'aᵐ × aⁿ = aᵐ⁺ⁿ | a⁻ⁿ = 1/aⁿ | a⁰ = 1 | √(n(n+1) + √(…)) = बड़ा गुणनखंड (n+1)'),
      _FEntry('Triangles & Circles', 'त्रिभुज एवं वृत्त', 'Centroid divides median 2:1 | Inradius r = Δ/s | Semicircle angle = 90° | PA × PB = PC × PD = PT²', 'केंद्रक माध्यिका को 2:1 में बाँटता है | अंतःत्रिज्या r = Δ/s | अर्धवृत्त कोण = 90° | PA × PB = PT²'),
      _FEntry('Polygons', 'बहुभुज के सूत्र', 'Sum of interior angles = (n−2)×180° | Each exterior = 360°/n | Diagonals = n(n−3)/2', 'अंतःकोणों का योग = (n−2)×180° | बाह्य कोण = 360°/n | विकर्णों की संख्या = n(n−3)/2'),
      _FEntry('2D & 3D Mensuration', '2D व 3D क्षेत्रमिति', 'Equilateral Δ=(√3/4)a² | Cylinder: πr²h | Cone: ⅓πr²h | Sphere: 4/3 πr³ (TSA 4πr²) | Hemisphere: 2/3 πr³', 'समबाहु Δ=(√3/4)a² | बेलन: πr²h | शंकु: ⅓πr²h | गोला: 4/3 πr³ | अर्धगोला: 2/3 πr³'),
      _FEntry('Trigonometry & Statistics', 'त्रिकोणमिति एवं सांख्यिकी', 'sin²θ+cos²θ=1 | 1+tan²θ=sec²θ | tanA·tanB=1 if A+B=90° | Mode = 3 Median − 2 Mean', 'sin²θ+cos²θ=1 | sec²θ−tan²θ=1 | यदि A+B=90° तो tanA·tanB=1 | बहुलक = 3 माध्यिका − 2 माध्य'),
    ],
    'reasoning': <_FEntry>[
      _FEntry('EJOTY & Reverse Positions', 'EJOTY एवं अक्षर क्रमांक', 'E=5, J=10, O=15, T=20, Y=25 | Reverse position = 27 − Forward position', 'E=5, J=10, O=15, T=20, Y=25 | विपरीत क्रम = 27 − सीधा क्रम'),
      _FEntry('Opposite Letter Pairs (Sum=27)', 'विपरीत अक्षर जोड़े (योग = 27)', 'A↔Z, B↔Y, C↔X, D↔W, E↔V, F↔U, G↔T, H↔S, I↔R, J↔Q, K↔P, L↔O, M↔N', 'A↔Z, B↔Y, C↔X, D↔W, E↔V, F↔U, G↔T, H↔S, I↔R, J↔Q, K↔P, L↔O, M↔N'),
      _FEntry('Clock Angle Formula', 'घड़ी के कोण का सूत्र', 'θ = |30H − 5.5M| | Reflex = 360° − θ | 0° & 180°: 11 times in 12 hrs | 90°: 22 times in 12 hrs', 'θ = |30H − 5.5M| | 12 घंटे में 0° व 180° = 11 बार | 90° (समकोण) = 22 बार'),
      _FEntry('Mirror & Water Image Time', 'दर्पण एवं जल प्रतिबिंब समय', 'Mirror: subtract from 11:60 (or 23:60) | Water: subtract from 18:30 (or 17:90 if min > 30)', 'दर्पण समय: 11:60 (या 23:60) से घटाएँ | जल समय: 18:30 (या 17:90) से घटाएँ'),
      _FEntry('Calendar Odd Days', 'कैलेंडर विषम दिन नियम', 'Normal yr = 1 odd day | Leap yr = 2 | 100 yrs = 5, 200 = 3, 300 = 1, 400 = 0 odd days', 'साधारण वर्ष = 1 विषम दिन | लीप वर्ष = 2 | 100 वर्ष = 5, 200 = 3, 300 = 1, 400 = 0 विषम दिन'),
      _FEntry('Leap Year & Repeat Calendar', 'लीप वर्ष एवं समान कैलेंडर', 'Century leap only if ÷ 400 | Repeats after: Leap +28 yrs, Leap+1 → +6 yrs, Leap+2/+3 → +11 yrs', 'शताब्दी लीप तभी जब 400 से विभाज्य हो | समान कैलेंडर: लीप +28, लीप+1 → +6, लीप+2/+3 → +11 वर्ष'),
      _FEntry('Ranking & Order Formula', 'क्रम एवं रैंकिंग सूत्र', 'Total = Left + Right − 1 | Between = Total − (L+R) | Overlap = (L+R) − Total − 2', 'कुल = बायाँ + दायाँ − 1 | बीच में = कुल − (L+R) | ओवरलैप = (L+R) − कुल − 2'),
      _FEntry('Dice & Cube Rules', 'पासा एवं घन नियम', 'Standard dice opposite sum = 7 | Cut into n³ cubes: 3-face=8 | 2-face=12(n−2) | 1-face=6(n−2)² | 0-face=(n−2)³', 'मानक पासा विपरीत योग = 7 | n³ घन: 3 सतह=8 | 2 सतह=12(n−2) | 1 सतह=6(n−2)² | रंगहीन=(n−2)³'),
      _FEntry('Counting Triangles & Squares', 'आकृति गिनना (त्रिभुज व वर्ग)', 'n parts from 1 vertex: Triangles = n(n+1)/2 | n×n grid: Squares = 1²+2²+…+n² | Rectangles = [n(n+1)/2]²', '1 शीर्ष से n भाग: त्रिभुज = n(n+1)/2 | n×n ग्रिड में वर्ग = Σn² | कुल आयत = [n(n+1)/2]²'),
      _FEntry('Direction, Shadow & Syllogism', 'दिशा, परछाई व न्याय निगमन', 'Morning shadow: West | Evening shadow: East | Shortest dist = √(a²+b²) | All A are B → Some B are A', 'सुबह परछाई पश्चिम, शाम को पूर्व में | न्यूनतम दूरी = √(a²+b²) | सभी A, B हैं → कुछ B, A हैं'),
      _FEntry('Number Series & Blood Relation', 'संख्या श्रृंखला व रक्त संबंध', 'Check: Diff/Double diff → Squares/Cubes → ×2±k → Primes | Male (+), Female (−), Married (=)', 'क्रम से जाँचें: अंतर → वर्ग/घन → गुणा±जोड़ → अभाज्य | पुरुष (+), महिला (−), विवाहित (=)'),
    ],
    'english': <_FEntry>[
      _FEntry('Subject-Verb Agreement (1)', 'कर्ता-क्रिया नियम (1)', 'Each, Every, Everyone, Neither, Either, None + Singular Verb | A number of + Plural | The number of + Singular', 'Each, Every, Neither, Either के साथ एकवचन क्रिया | A number of + बहुवचन | The number of + एकवचन'),
      _FEntry('Subject-Verb Agreement (2)', 'कर्ता-क्रिया नियम (2)', 'With "as well as, along with, together with": verb agrees with FIRST subject | With "either..or, neither..nor": NEAREST subject', 'as well as / along with में पहले कर्ता के अनुसार | either..or / neither..nor में निकटतम कर्ता के अनुसार'),
      _FEntry('Conditional Sentences', 'शर्त वाले वाक्य (Conditionals)', 'Type 1: If + V1 → will + V1 | Type 2: If + V2/were → would + V1 | Type 3: If + had + V3 → would have + V3', 'Type 1: If+V1 → will+V1 | Type 2: If+V2/were → would+V1 | Type 3: If+had+V3 → would have+V3'),
      _FEntry('Conjunction Pairs', 'सही संयोजक जोड़े', 'Hardly/Scarcely … when | No sooner … than | Lest … should | Although/Though … yet (never "but")', 'Hardly/Scarcely के साथ when | No sooner के साथ than | Lest के साथ should | Although के साथ yet'),
      _FEntry('Active ↔ Passive Voice', 'एक्टिव ↔ पैसिव वॉइस', 'Simple Present: is/am/are + V3 | Simple Past: was/were + V3 | Continuous: being + V3 | Perfect: been + V3', 'Simple Present: is/am/are+V3 | Past: was/were+V3 | Continuous: being+V3 | Perfect: been+V3'),
      _FEntry('Direct ↔ Indirect Speech', 'डायरेक्ट ↔ इनडायरेक्ट स्पीच', 'V1 → V2 | is/am/are → was/were | has/have → had | will → would | today → that day | Universal truth unchanged', 'V1 → V2 | is/am/are → was/were | has/have → had | will → would | Universal truth का tense नहीं बदलता'),
      _FEntry('Fixed Prepositions', 'निश्चित पूर्वसर्ग (Prepositions)', 'Senior/Junior/Superior/Prefer + TO (never "than") | Die OF disease | Angry WITH person, AT thing | Abide BY', 'Senior/Junior/Prefer के साथ TO लगता है | बीमारी से मृत्यु: Die OF | व्यक्ति से नाराज़: Angry WITH'),
      _FEntry('Articles & Since/For', 'आर्टिकल एवं Since/For', 'A/An by SOUND (an hour, a university) | THE before rivers, oceans, superlatives | SINCE = point of time | FOR = duration', 'A/An उच्चारण से लगते हैं | SINCE = निश्चित समय बिंदु | FOR = समय अवधि'),
      _FEntry('Unless / Until & Too…to', 'Unless/Until एवं Too…to', 'Unless & Until are negative — never use "not" in their clause | Until = time, Unless = condition', 'Unless व Until स्वयं नकारात्मक हैं — इनके खंड में not नहीं लगता | Until = समय, Unless = शर्त'),
      _FEntry('Top Phrasal Verbs', 'प्रमुख Phrasal Verbs', 'Call off: Cancel | Give up: Quit | Look after: Take care | Put off: Postpone | Break into: Enter forcibly | Carry on: Continue', 'Call off: रद्द करना | Give up: हार मानना | Look after: देखभाल | Put off: टालना | Carry on: जारी रखना'),
      _FEntry('High-Yield Idioms', 'प्रमुख मुहावरे (Idioms)', 'Once in a blue moon: Rarely | Break the ice: Start talk | Burn midnight oil: Work late | Spill the beans: Reveal secret', 'Once in a blue moon: कभी-कभार | Break the ice: चुप्पी तोड़ना | Burn midnight oil: देर रात तक मेहनत'),
      _FEntry('One-Word Substitutions', 'वाक्यांश के लिए एक शब्द', 'Omnipotent: All-powerful | Omniscient: Knows all | Panacea: Cure for all | Ephemeral: Short-lived | Infallible: Never fails', 'Omnipotent: सर्वशक्तिमान | Omniscient: सर्वज्ञ | Panacea: रामबाण | Ephemeral: क्षणभंगुर | Infallible: अचूक'),
    ],
    'hindi': <_FEntry>[
      _FEntry('स्वर संधि के 5 भेद', 'स्वर संधि के 5 भेद', 'दीर्घ (आ, ई, ऊ: विद्यालय) | गुण (ए, ओ, अर्: नरेंद्र) | वृद्धि (ऐ, औ: एकैक) | यण (य्, व्, र्: अत्यधिक) | अयादि (अय्, अव्: नयन)', 'दीर्घ (आ, ई, ऊ: विद्यालय) | गुण (ए, ओ, अर्: नरेंद्र) | वृद्धि (ऐ, औ: एकैक) | यण (य्, व्, र्: अत्यधिक) | अयादि (अय्, अव्: नयन)'),
      _FEntry('व्यंजन एवं विसर्ग संधि', 'व्यंजन एवं विसर्ग संधि', 'व्यंजन: जगत्+नाथ=जगन्नाथ, वाक्+ईश=वागीश, उत्+लास्=उल्लास | विसर्ग: मनः+योग=मनोयोग, निः+रोग=नीरोग', 'व्यंजन: वाक्+ईश=वागीश, जगत्+नाथ=जगन्नाथ | विसर्ग: मनः+हर=मनोहर, निः+धन=निर्धन'),
      _FEntry('समास के 6 भेद व पहचान', 'समास के 6 भेद व पहचान', 'अव्ययीभाव (यथाशक्ति) | तत्पुरुष (राजपुत्र) | कर्मधारय (नीलकमल) | द्विगु (चौराहा) | द्वंद्व (माता-पिता) | बहुव्रीहि (दशानन)', 'अव्ययीभाव (यथाशक्ति) | तत्पुरुष (राजपुत्र) | कर्मधारय (नीलकमल) | द्विगु (चौराहा) | द्वंद्व (माता-पिता) | बहुव्रीहि (दशानन)'),
      _FEntry('प्रमुख अलंकार व पहचान', 'प्रमुख अलंकार व पहचान', 'अनुप्रास (वर्ण आवृत्ति) | यमक (कनक-कनक) | श्लेष (एक शब्द अनेक अर्थ) | उपमा (सा, सी, सम) | उत्प्रेक्षा (मानो/जनु)', 'अनुप्रास (वर्ण आवृत्ति) | यमक (कनक-कनक) | श्लेष (रहिमन पानी राखिए) | उपमा (सा/सी/सम) | उत्प्रेक्षा (मानो/जनु)'),
      _FEntry('रस एवं स्थायी भाव', 'रस एवं स्थायी भाव', 'शृंगार (रति) | हास्य (हास) | करुण (शोक) | वीर (उत्साह) | रौद्र (क्रोध) | भयानक (भय) | अद्भुत (विस्मय) | शांत (निर्वेद)', 'शृंगार–रति | हास्य–हास | करुण–शोक | वीर–उत्साह | रौद्र–क्रोध | भयानक–भय | अद्भुत–विस्मय | शांत–निर्वेद'),
      _FEntry('प्रमुख तत्सम ↔ तद्भव', 'प्रमुख तत्सम ↔ तद्भव', 'अग्नि–आग | अक्षि–आँख | कर्पूर–कपूर | क्षीर–खीर | घृत–घी | दुग्ध–दूध | हस्त–हाथ | प्रस्तर–पत्थर | मयूर–मोर | रात्रि–रात', 'अग्नि→आग | अक्षि→आँख | कर्पूर→कपूर | क्षीर→खीर | घृत→घी | दुग्ध→दूध | हस्त→हाथ | प्रस्तर→पत्थर'),
      _FEntry('प्रमुख विलोम शब्द', 'प्रमुख विलोम शब्द', 'अमृत–विष | अथ–इति | अनुराग–विराग | उत्कर्ष–अपकर्ष | ऋजु–वक्र | कृतज्ञ–कृतघ्न | जंगम–स्थावर | प्रत्यक्ष–परोक्ष | मूक–वाचाल', 'अमृत×विष | अथ×इति | अनुराग×विराग | उत्कर्ष×अपकर्ष | ऋजु×वक्र | कृतज्ञ×कृतघ्न | जंगम×स्थावर'),
      _FEntry('प्रमुख पर्यायवाची शब्द', 'प्रमुख पर्यायवाची शब्द', 'कमल: जलज, पंकज, नीरज, सरोज | अग्नि: अनल, पावक, दहन | सूर्य: दिनकर, भास्कर, आदित्य | हवा: पवन, अनिल, समीर', 'कमल: जलज, पंकज, अरविंद | अग्नि: अनल, पावक | सूर्य: दिनकर, भास्कर | हवा: अनिल, समीर, पवन'),
      _FEntry('वाक्यांश के लिए एक शब्द', 'वाक्यांश के लिए एक शब्द', 'सब जानने वाला: सर्वज्ञ | कभी बूढ़ा न हो: अजर | शत्रुहीन: अजातशत्रु | जानने की इच्छा: जिज्ञासा | उपकार मानने वाला: कृतज्ञ', 'सब जानने वाला: सर्वज्ञ | कभी बूढ़ा न हो: अजर | शत्रुहीन: अजातशत्रु | कम बोलने वाला: मितभाषी'),
      _FEntry('समश्रुत भिन्नार्थक शब्द', 'समश्रुत भिन्नार्थक शब्द', 'अनल (आग) – अनिल (हवा) | कुल (वंश) – कूल (किनारा) | अंश (भाग) – अंस (कंधा) | अवधि (समय) – अवधी (भाषा)', 'अनल (आग) – अनिल (हवा) | कुल (वंश) – कूल (किनारा) | अंश (भाग) – अंस (कंधा) | अवधि (समय) – अवधी (भाषा)'),
      _FEntry('मुहावरे एवं लोकोक्तियाँ', 'मुहावरे एवं लोकोक्तियाँ', 'नौ दो ग्यारह होना (भाग जाना) | गागर में सागर भरना (थोड़े में बहुत) | अधजल गगरी छलकत जाय (दिखावा) | नाच न जाने आँगन टेढ़ा', 'नौ दो ग्यारह होना: भाग जाना | गागर में सागर भरना: संक्षेप में बहुत कहना | नाच न जाने आँगन टेढ़ा: बहाना बनाना'),
      _FEntry('शुद्ध वर्तनी व प्रमुख रचनाएँ', 'शुद्ध वर्तनी व प्रमुख रचनाएँ', 'शुद्ध: कवयित्री, उज्ज्वल, शृंगार, आशीर्वाद, ज्योत्स्ना, संन्यासी | प्रेमचंद: गोदान | प्रसाद: कामायनी | दिनकर: उर्वशी', 'शुद्ध वर्तनी: कवयित्री, उज्ज्वल, शृंगार, आशीर्वाद, ज्योत्स्ना | प्रेमचंद: गोदान | महादेवी वर्मा: यामा'),
    ],
  };
}

class _FTab {
  final String key;
  final String emoji;
  final String en;
  final String hi;
  const _FTab(this.key, this.emoji, this.en, this.hi);
}

class _FEntry {
  final String titleEn;
  final String titleHi;
  final String bodyEn;
  final String bodyHi;
  const _FEntry(this.titleEn, this.titleHi, this.bodyEn, this.bodyHi);

  bool matches(String q) =>
      titleEn.toLowerCase().contains(q) ||
      titleHi.toLowerCase().contains(q) ||
      bodyEn.toLowerCase().contains(q) ||
      bodyHi.toLowerCase().contains(q);
}
