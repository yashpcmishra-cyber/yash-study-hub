import 'package:cloud_firestore/cloud_firestore.dart';

/// Video folders that belong to the FREE "Video Classes" section (not to a
/// paid batch) store this value in their `batchId` field.
const String kFreeVideoBatchId = 'free';

DateTime? _dt(dynamic v) => v is Timestamp ? v.toDate() : null;

int? _optInt(dynamic v) => v is num ? v.toInt() : null;

int _nonNeg(dynamic v) {
  final n = v is num ? v.toInt() : 0;
  return n < 0 ? 0 : n;
}

/// Adds calendar months to a date (31 Jan + 1 month = last day of Feb) and
/// returns the END of that day (23:59:59), so "valid till 24 Sep" really
/// means the whole of 24 Sep.
DateTime addMonthsEndOfDay(DateTime from, int months) {
  final total = from.month - 1 + months;
  final y = from.year + total ~/ 12;
  final m = total % 12 + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  final d = from.day > lastDay ? lastDay : from.day;
  return DateTime(y, m, d, 23, 59, 59);
}

String monthsText(int n) => n == 1 ? '1 month' : '$n months';

/// Oldest first (the order the admin added things). Old items that have no
/// `createdAt` yet come first, alphabetically.
int compareCreatedAsc(DateTime? a, DateTime? b, String titleA, String titleB) {
  final ta = titleA.toLowerCase();
  final tb = titleB.toLowerCase();
  if (a == null && b == null) return ta.compareTo(tb);
  if (a == null) return -1;
  if (b == null) return 1;
  final c = a.compareTo(b);
  return c != 0 ? c : ta.compareTo(tb);
}

/// Admin's hand-made order first (the `order` number, lower = higher up).
/// Items that have no `order` yet (never arranged, or added after the last
/// arranging) come AFTER the arranged ones, oldest first - so a list nobody
/// has arranged looks exactly as it did before, and a newly added item lands
/// at the end.

const Map<String, int> _kMonthMap = {
  'jan': 1, 'january': 1, 'feb': 2, 'february': 2, 'mar': 3, 'march': 3,
  'apr': 4, 'april': 4, 'may': 5, 'jun': 6, 'june': 6, 'jul': 7, 'july': 7,
  'aug': 8, 'august': 8, 'sep': 9, 'sept': 9, 'september': 9,
  'oct': 10, 'october': 10, 'nov': 11, 'november': 11, 'dec': 12, 'december': 12,
  'जनवरी': 1, 'फरवरी': 2, 'मार्च': 3, 'अप्रैल': 4, 'मई': 5, 'जून': 6,
  'जुलाई': 7, 'अगस्त': 8, 'सितंबर': 9, 'अक्टूबर': 10, 'नवंबर': 11, 'दिसंबर': 12,
};

final RegExp _reIsoDate = RegExp(r'\b(20\d{2})[-/](0?[1-9]|1[0-2])(?:[-/](0?[1-9]|[12]\d|3[01]))?\b');
final RegExp _reMonthDate = RegExp(
  r"(?:(?:\b[0-3]?\d\s*[-–]\s*)?\b([0-3]?\d)(?!\d)(?:st|nd|rd|th)?\s+)?(?:\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\b|(जनवरी|फरवरी|मार्च|अप्रैल|मई|जून|जुलाई|अगस्त|सितंबर|अक्टूबर|नवंबर|दिसंबर))(?:[.,\s-]+([0-3]?\d)(?!\d)(?:st|nd|rd|th)?)?(?:[.,\s-]+(20\d{2}|'\d{2}))?",
  caseSensitive: false,
);
final RegExp _rePartNum = RegExp(r'\b(?:part|set|week|test|भाग)\s*[-:#]?\s*(\d+)\b', caseSensitive: false);

int extractTitleDateMs(String title, DateTime? fallback) {
  final iso = _reIsoDate.firstMatch(title);
  if (iso != null) {
    final y = int.parse(iso.group(1)!);
    final m = int.parse(iso.group(2)!);
    final d = iso.group(3) != null ? int.parse(iso.group(3)!) : 0;
    return d > 0 ? DateTime.utc(y, m, d).millisecondsSinceEpoch : DateTime.utc(y, m + 1, 0).millisecondsSinceEpoch;
  }
  final mm = _reMonthDate.firstMatch(title);
  if (mm != null) {
    final raw = (mm.group(2) ?? mm.group(3) ?? '').toLowerCase();
    final mo = _kMonthMap[raw] ?? 0;
    if (mo > 0) {
      if (raw == 'may' && mm.group(1) == null && mm.group(4) == null && mm.group(5) == null) return 0;
      var yr = mm.group(5) != null ? int.parse(mm.group(5)!.replaceAll("'", '')) : 0;
      if (yr > 0 && yr < 100) yr += 2000;
      if (yr == 0) yr = (fallback ?? DateTime.now()).toUtc().year;
      final dy = int.tryParse(mm.group(4) ?? mm.group(1) ?? '') ?? 0;
      return (dy >= 1 && dy <= 31)
          ? DateTime.utc(yr, mo, dy).millisecondsSinceEpoch
          : DateTime.utc(yr, mo + 1, 0).millisecondsSinceEpoch;
    }
  }
  return 0;
}

int extractPartNumber(String title) {
  final m = _rePartNum.firstMatch(title);
  return m != null ? (int.tryParse(m.group(1)!) ?? 0) : 0;
}

/// Latest-First content comparator (December -> November -> October, Part 2 -> Part 1,
/// overriding stale auto-fetched `order` values on dated items, then newest createdAt).
int compareContentLatestFirst(int? orderA, int? orderB, DateTime? a, DateTime? b, String titleA, String titleB) {
  final da = extractTitleDateMs(titleA, a);
  final db = extractTitleDateMs(titleB, b);
  if (da != db) return db.compareTo(da);
  if (da > 0) {
    final pa = extractPartNumber(titleA);
    final pb = extractPartNumber(titleB);
    if (pa != pb) return pb.compareTo(pa);
  }
  if (orderA != null && orderB != null) {
    final c = orderA.compareTo(orderB);
    if (c != 0) return c;
  } else if (orderA != null) {
    return -1;
  } else if (orderB != null) {
    return 1;
  }
  final ta = a?.millisecondsSinceEpoch ?? 0;
  final tb = b?.millisecondsSinceEpoch ?? 0;
  if (ta != tb) return tb.compareTo(ta);
  return titleA.toLowerCase().compareTo(titleB.toLowerCase());
}

int compareOrderThenCreated(int? orderA, int? orderB, DateTime? a, DateTime? b, String titleA, String titleB) {
  if (orderA != null && orderB != null) {
    final c = orderA.compareTo(orderB);
    return c != 0 ? c : compareCreatedAsc(a, b, titleA, titleB);
  }
  if (orderA != null) return -1;
  if (orderB != null) return 1;
  return compareCreatedAsc(a, b, titleA, titleB);
}

class BatchModel {
  final String id;
  final String title;
  final int price;
  final String? iconUrl;
  final int videos;
  final int pdfs;
  final DateTime? createdAt;
  // How long a student's access lasts after it is granted, in months.
  // 0 = lifetime (also what every older batch without this field means).
  final int validityMonths;
  // true = "Mock Test Series": a paid product with ONLY mock tests (no
  // videos / PDFs). Old batches have no such field, so they stay normal.
  final bool mockOnly;
  // Admin's manual position (null = never arranged).
  final int? order;

  BatchModel({
    required this.id,
    required this.title,
    required this.price,
    this.iconUrl,
    this.videos = 0,
    this.pdfs = 0,
    this.createdAt,
    this.validityMonths = 0,
    this.mockOnly = false,
    this.order,
  });

  bool get hasValidity => validityMonths > 0;
  String get validityLabel => 'Valid for ${monthsText(validityMonths)}';

  factory BatchModel.fromMap(String id, Map<String, dynamic> m) => BatchModel(
        id: id,
        title: m['title'] ?? '',
        price: (m['price'] as num?)?.toInt() ?? 0,
        iconUrl: m['iconUrl'],
        videos: _nonNeg(m['videos']),
        pdfs: _nonNeg(m['pdfs']),
        createdAt: _dt(m['createdAt']),
        validityMonths: _nonNeg(m['validityMonths']),
        mockOnly: m['mockOnly'] == true,
        order: _optInt(m['order']),
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'price': price,
        'iconUrl': iconUrl,
        'videos': videos,
        'pdfs': pdfs,
        'isLocked': true,
        'validityMonths': validityMonths,
        'mockOnly': mockOnly,
      };
}

class PdfFolderModel {
  final String id;
  final String name;
  final String type; // "free" | "batch"
  // First paid batch of the folder. Kept (always = batchIds.first) so older
  // folders and older app versions keep working.
  final String? batchId;
  // Paid batches this folder is shown in (max 3). Old folders only have
  // `batchId`, so it is turned into a 1-item list here.
  final List<String> batchIds;
  final DateTime? createdAt;
  final int? order;
  // FREE folders only: the GitHub job (twice a month) adds 20 bilingual MCQs per subject
  // as PDFs into this folder. Missing field (old folders) = ON; the admin can switch it off.
  final bool autoMonthlyMcq;

  PdfFolderModel({required this.id, required this.name, required this.type, this.batchId, List<String>? batchIds, this.createdAt, this.order, this.autoMonthlyMcq = true})
      : batchIds = batchIds ?? ((batchId != null && batchId.isNotEmpty) ? <String>[batchId] : <String>[]);

  factory PdfFolderModel.fromMap(String id, Map<String, dynamic> m) {
    final single = m['batchId'] is String && (m['batchId'] as String).isNotEmpty ? m['batchId'] as String : null;
    final multi = (m['batchIds'] is List) ? (m['batchIds'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : <String>[];
    return PdfFolderModel(
      id: id,
      name: m['name'] ?? '',
      type: m['type'] ?? 'free',
      batchId: multi.isNotEmpty ? multi.first : single,
      batchIds: multi.isNotEmpty ? multi : (single != null ? <String>[single] : <String>[]),
      createdAt: _dt(m['createdAt']),
      order: _optInt(m['order']),
      autoMonthlyMcq: m['autoMonthlyMcq'] != false,
    );
  }

  Map<String, dynamic> toMap() => {'name': name, 'type': type, 'batchId': batchId, 'batchIds': batchIds};
}

class PdfModel {
  final String id;
  final String title;
  final String? iconUrl;
  final String driveLink; // Drive link OR Firebase Storage download URL (both work the same way)
  final String? batchId;
  final String? folderId;
  final DateTime? createdAt;
  final int? order;

  PdfModel({
    required this.id,
    required this.title,
    this.iconUrl,
    required this.driveLink,
    this.batchId,
    this.folderId,
    this.createdAt,
    this.order,
  });

  factory PdfModel.fromMap(String id, Map<String, dynamic> m) => PdfModel(
        id: id,
        title: m['title'] ?? '',
        iconUrl: m['iconUrl'],
        driveLink: m['driveLink'] ?? '',
        batchId: m['batchId'],
        folderId: m['folderId'],
        createdAt: _dt(m['createdAt']),
        order: _optInt(m['order']),
      );

  Map<String, dynamic> toMap() => {'title': title, 'iconUrl': iconUrl, 'driveLink': driveLink, 'batchId': batchId, 'folderId': folderId};
}

class VideoFolderModel {
  final String id;
  final String name;
  final String batchId; // a paid batch id, or kFreeVideoBatchId for the free section
  final DateTime? createdAt;
  final int? order;

  VideoFolderModel({required this.id, required this.name, required this.batchId, this.createdAt, this.order});

  factory VideoFolderModel.fromMap(String id, Map<String, dynamic> m) => VideoFolderModel(
        id: id,
        name: m['name'] ?? '',
        batchId: m['batchId'] ?? '',
        createdAt: _dt(m['createdAt']),
        order: _optInt(m['order']),
      );

  Map<String, dynamic> toMap() => {'name': name, 'batchId': batchId};
}

class VideoModel {
  final String id;
  final String title;
  final String? thumbUrl;
  final String youtubeLink;
  final String? batchId;
  final String? folderId;
  final String source; // "upload" | "youtube_auto"
  final DateTime? publishedAt; // set by the YouTube auto-fetch script
  final DateTime? createdAt;
  final bool hidden; // true = admin hid an auto-fetched video
  // Admin's manual position INSIDE a folder (null = never arranged).
  final int? order;

  VideoModel({
    required this.id,
    required this.title,
    this.thumbUrl,
    required this.youtubeLink,
    this.batchId,
    this.folderId,
    this.source = 'upload',
    this.publishedAt,
    this.createdAt,
    this.hidden = false,
    this.order,
  });

  factory VideoModel.fromMap(String id, Map<String, dynamic> m) => VideoModel(
        id: id,
        title: m['title'] ?? '',
        thumbUrl: m['thumbUrl'],
        youtubeLink: m['youtubeLink'] ?? '',
        batchId: m['batchId'],
        folderId: m['folderId'],
        source: m['source'] ?? 'upload',
        publishedAt: _dt(m['publishedAt']),
        createdAt: _dt(m['createdAt']),
        hidden: m['hidden'] == true,
        order: _optInt(m['order']),
      );

  /// One entry of the `appConfig/latestVideos` list written by the
  /// fetch-videos script.
  factory VideoModel.fromLatestMap(Map<String, dynamic> m) => VideoModel(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        thumbUrl: m['thumbUrl'] is String ? m['thumbUrl'] as String : null,
        youtubeLink: (m['youtubeLink'] ?? '').toString(),
        source: 'youtube_auto',
        publishedAt: DateTime.tryParse((m['publishedAt'] ?? '').toString()),
      );

  Map<String, dynamic> toMap() => {'title': title, 'thumbUrl': thumbUrl, 'youtubeLink': youtubeLink, 'batchId': batchId, 'folderId': folderId, 'source': source};
}

/// Newest video first. Videos with no date go last.
int compareVideosNewestFirst(VideoModel a, VideoModel b) {
  final da = a.publishedAt ?? a.createdAt;
  final dbb = b.publishedAt ?? b.createdAt;
  if (da == null && dbb == null) {
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }
  if (da == null) return 1;
  if (dbb == null) return -1;
  return dbb.compareTo(da);
}

class NewsItemModel {
  final String id;
  final String category;
  final String categoryLabel;
  final String title;
  final String link;
  final String? image;

  NewsItemModel({required this.id, required this.category, required this.categoryLabel, required this.title, required this.link, this.image});

  factory NewsItemModel.fromMap(String id, Map<String, dynamic> m) => NewsItemModel(
        id: id,
        category: m['category'] ?? '',
        categoryLabel: m['categoryLabel'] ?? '',
        title: m['title'] ?? '',
        link: m['link'] ?? '',
        image: m['image'],
      );
}

/// Daily CA topics: key -> [English label, Hindi label]. Script (fetch-daily-ca.js)
/// sirf yahi keys use karti hai.
const Map<String, List<String>> kDailyCaTopics = {
  'national': ['National', '\u0930\u093E\u0937\u094D\u091F\u094D\u0930\u0940\u092F'],
  'international': ['International', '\u0905\u0902\u0924\u0930\u094D\u0930\u093E\u0937\u094D\u091F\u094D\u0930\u0940\u092F'],
  'states': ['State News', '\u0930\u093E\u091C\u094D\u092F \u0938\u092E\u093E\u091A\u093E\u0930'],
  'economy': ['Economy', '\u0905\u0930\u094D\u0925\u0935\u094D\u092F\u0935\u0938\u094D\u0925\u093E'],
  'banking': ['Banking & Finance', '\u092C\u0948\u0902\u0915\u093F\u0902\u0917 \u0935 \u0935\u093F\u0924\u094D\u0924'],
  'trade': ['Trade & Commerce', '\u0935\u094D\u092F\u093E\u092A\u093E\u0930 \u0935 \u0935\u093E\u0923\u093F\u091C\u094D\u092F'],
  'polity': ['Polity & Governance', '\u0930\u093E\u091C\u0935\u094D\u092F\u0935\u0938\u094D\u0925\u093E'],
  'schemes': ['Schemes', '\u092F\u094B\u091C\u0928\u093E\u090F\u0902'],
  'appointments': ['Appointments', '\u0928\u093F\u092F\u0941\u0915\u094D\u0924\u093F\u092F\u093E\u0902'],
  'awards': ['Awards', '\u092A\u0941\u0930\u0938\u094D\u0915\u093E\u0930'],
  'sports': ['Sports', '\u0916\u0947\u0932'],
  'days': ['Important Days', '\u092E\u0939\u0924\u094D\u0935\u092A\u0942\u0930\u094D\u0923 \u0926\u093F\u0935\u0938'],
  'summits': ['Summits & Conferences', '\u0938\u092E\u094D\u092E\u0947\u0932\u0928 \u0935 \u092C\u0948\u0920\u0915\u0947\u0902'],
  'mou': ['Agreements & MoUs', '\u0938\u092E\u091D\u094C\u0924\u0947 \u0935 \u090F\u092E\u0913\u092F\u0942'],
  'reports': ['Reports & Indices', '\u0930\u093F\u092A\u094B\u0930\u094D\u091F \u0935 \u0938\u0942\u091A\u0915\u093E\u0902\u0915'],
  'books': ['Books & Authors', '\u092A\u0941\u0938\u094D\u0924\u0915\u0947\u0902 \u0935 \u0932\u0947\u0916\u0915'],
  'obituary': ['Obituary', '\u0928\u093F\u0927\u0928'],
  'defence': ['Defence', '\u0930\u0915\u094D\u0937\u093E'],
  'security': ['Internal Security', '\u0906\u0902\u0924\u0930\u093F\u0915 \u0938\u0941\u0930\u0915\u094D\u0937\u093E'],
  'science_tech': ['Science & Tech', '\u0935\u093F\u091C\u094D\u091E\u093E\u0928 \u0935 \u0924\u0915\u0928\u0940\u0915'],
  'space': ['Space', '\u0905\u0902\u0924\u0930\u093F\u0915\u094D\u0937'],
  'environment': ['Environment', '\u092A\u0930\u094D\u092F\u093E\u0935\u0930\u0923'],
  'energy': ['Energy & Power', '\u090A\u0930\u094D\u091C\u093E'],
  'agriculture': ['Agriculture', '\u0915\u0943\u0937\u093F'],
  'health': ['Health', '\u0938\u094D\u0935\u093E\u0938\u094D\u0925\u094D\u092F'],
  'education': ['Education', '\u0936\u093F\u0915\u094D\u0937\u093E'],
  'infrastructure': ['Railways & Infra', '\u0930\u0947\u0932\u0935\u0947 \u0935 \u0905\u0935\u0938\u0902\u0930\u091A\u0928\u093E'],
  'culture': ['Culture & Heritage', '\u0938\u0902\u0938\u094D\u0915\u0943\u0924\u093F \u0935 \u0935\u093F\u0930\u093E\u0938\u0924'],
  'misc': ['Others', '\u0905\u0928\u094D\u092F'],
};

/// One bilingual current-affairs line (auto-filled from PIB). Ek din ki saari
/// lines Firestore ke ek hi document (dailyCA/{yyyy-MM-dd}) mein 'items' list
/// mein rehti hain, isliye ek din dekhne par sirf 1 read lagta hai.
class DailyCAModel {
  final String id;
  final String date; // yyyy-MM-dd (IST)
  final String topic;
  final String en;
  final String hi;
  final String source;
  final String link;
  final int sortKey;
  final String imageUrl;

  DailyCAModel({
    required this.id,
    required this.date,
    required this.topic,
    required this.en,
    required this.hi,
    required this.source,
    required this.link,
    required this.sortKey,
    this.imageUrl = '',
  });

  factory DailyCAModel.fromMap(String date, Map<String, dynamic> m) => DailyCAModel(
        id: (m['id'] ?? '').toString(),
        date: date,
        topic: (m['topic'] ?? 'misc').toString(),
        en: (m['en'] ?? '').toString(),
        hi: (m['hi'] ?? '').toString(),
        source: (m['source'] ?? 'PIB').toString(),
        link: (m['link'] ?? '').toString(),
        sortKey: m['sortKey'] is num ? (m['sortKey'] as num).toInt() : 0,
        imageUrl: (m['image'] ?? m['imageUrl'] ?? m['img'] ?? m['thumb'] ?? '').toString(),
      );
}

class AccessRequestModel {
  final String id; // format: {studentEmail}_{batchId}, same pattern as batchAccess
  final String studentName;
  final String studentEmail;
  final String studentPhone; // optional — WhatsApp/SMS number student can give so admin can actually reach them
  final String batchId;
  final String batchTitle;
  final DateTime? requestedAt;

  AccessRequestModel({required this.id, this.studentName = '', required this.studentEmail, this.studentPhone = '', required this.batchId, required this.batchTitle, this.requestedAt});

  factory AccessRequestModel.fromMap(String id, Map<String, dynamic> m) => AccessRequestModel(
        id: id,
        studentName: m['studentName'] ?? '',
        studentEmail: m['studentEmail'] ?? '',
        studentPhone: m['studentPhone'] ?? '',
        batchId: m['batchId'] ?? '',
        batchTitle: m['batchTitle'] ?? '',
        requestedAt: _dt(m['requestedAt']),
      );
}

/// A student who has been granted access to a paid batch (batchAccess doc).
class AccessGrantModel {
  final String id; // {studentEmail}_{batchId}
  final String studentEmail;
  final String batchId;
  final DateTime? grantedAt;
  final DateTime? expiresAt; // null = lifetime access
  // false = granted by hand from the admin's "Manual grant" box: the student
  // does NOT need an access code. Every older record has no such field, so it
  // stays "code required" (true).
  final bool codeRequired;

  AccessGrantModel({required this.id, required this.studentEmail, required this.batchId, this.grantedAt, this.expiresAt, this.codeRequired = true});

  factory AccessGrantModel.fromMap(String id, Map<String, dynamic> m) => AccessGrantModel(
        id: id,
        studentEmail: m['studentEmail'] ?? '',
        batchId: m['batchId'] ?? '',
        grantedAt: _dt(m['grantedAt']),
        expiresAt: _dt(m['expiresAt']),
        codeRequired: m['codeRequired'] != false,
      );

  bool get isExpired => expiresAt != null && !DateTime.now().isBefore(expiresAt!);
}

/// Result of checking one student's access to one paid batch.
/// [granted] = the code is right AND the access has not run out.
/// [expired] = the access existed, but its time limit is over.
class AccessCheck {
  final bool granted;
  final bool expired;
  final bool revoked;
  final DateTime? expiresAt; // null = lifetime, or not known
  final int? revokedAtMs;
  final int? grantedAtMs;
  const AccessCheck({
    this.granted = false,
    this.expired = false,
    this.revoked = false,
    this.expiresAt,
    this.revokedAtMs,
    this.grantedAtMs,
  });
}

/// What the admin gets back after granting access: the code to share, and
/// the date the access runs out (null = lifetime).
class GrantResult {
  final String code; // empty when the grant needs no code (manual grant)
  final DateTime? expiresAt;
  final bool codeRequired;
  const GrantResult(this.code, this.expiresAt, {this.codeRequired = true});
}

/// Marker used by the "Copy folder" feature: this destination = the FREE
/// section (Free PDFs / Free Video Classes / Free Mock Tests). Any other
/// destination value is a paid batch id.
const String kCopyFreeDest = 'free';

/// A student's own profile (students/{uid}, uid = Firebase Auth uid).
/// `profileComplete` gates the mandatory Login -> Profile Setup -> Home
/// flow in splash_screen.dart: it only flips to true once the student has
/// filled State/District/Gender/Qualification at least once.
class StudentModel {
  final String uid;
  final String name;
  final String email;
  final String state;
  final String district;
  final String gender;
  final String qualification;
  final bool profileComplete;
  final DateTime? createdAt;
  // Notification ke liye chune hue exams (topic ids, jaise exam_bank_po)
  final List<String> exams;
  final String customExam;

  StudentModel({
    required this.uid,
    this.name = '',
    this.email = '',
    this.state = '',
    this.district = '',
    this.gender = '',
    this.qualification = '',
    this.profileComplete = false,
    this.createdAt,
    this.exams = const [],
    this.customExam = '',
  });

  factory StudentModel.fromMap(String uid, Map<String, dynamic> m) => StudentModel(
        uid: uid,
        name: m['name'] ?? '',
        email: m['email'] ?? '',
        state: m['state'] ?? '',
        district: m['district'] ?? '',
        gender: m['gender'] ?? '',
        qualification: m['qualification'] ?? '',
        profileComplete: m['profileComplete'] == true,
        createdAt: _dt(m['createdAt']),
        exams: m['exams'] is List ? (m['exams'] as List).map((e) => e.toString()).toList() : const [],
        customExam: (m['customExam'] ?? '').toString(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'state': state,
        'district': district,
        'gender': gender,
        'qualification': qualification,
        'profileComplete': profileComplete,
        'exams': exams,
        'customExam': customExam,
      };

  StudentModel copyWith({
    String? name,
    String? state,
    String? district,
    String? gender,
    String? qualification,
    bool? profileComplete,
    List<String>? exams,
    String? customExam,
  }) =>
      StudentModel(
        uid: uid,
        name: name ?? this.name,
        email: email,
        state: state ?? this.state,
        district: district ?? this.district,
        gender: gender ?? this.gender,
        qualification: qualification ?? this.qualification,
        profileComplete: profileComplete ?? this.profileComplete,
        createdAt: createdAt,
        exams: exams ?? this.exams,
        customExam: customExam ?? this.customExam,
      );
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final DateTime? sentAt;
  // FCM topic: khali = sabhi students; 'exam_...' = sirf us exam ke students.
  final String topic;

  NotificationModel({required this.id, required this.title, required this.body, this.sentAt, this.topic = ''});

  factory NotificationModel.fromMap(String id, Map<String, dynamic> m) => NotificationModel(
        id: id,
        title: m['title'] ?? '',
        body: m['body'] ?? '',
        sentAt: _dt(m['sentAt']),
        topic: (m['topic'] ?? '').toString(),
      );
}

class MockTestFolderModel {
  final String id;
  final String examName; // e.g. "SSC CGL", "Banking PO"
  final DateTime? createdAt;
  // Paid batches this folder is shown in (max 3). Empty / missing = FREE
  // folder (old folders have no such field, so they stay free).
  final List<String> batchIds;
  final int? order;

  MockTestFolderModel({required this.id, required this.examName, this.createdAt, this.batchIds = const [], this.order});

  bool get isFree => batchIds.isEmpty;

  factory MockTestFolderModel.fromMap(String id, Map<String, dynamic> m) => MockTestFolderModel(
        id: id,
        examName: m['examName'] ?? '',
        createdAt: _dt(m['createdAt']),
        batchIds: (m['batchIds'] is List) ? (m['batchIds'] as List).map((e) => e.toString()).toList() : <String>[],
        order: _optInt(m['order']),
      );

  Map<String, dynamic> toMap() => {'examName': examName};
}

class MockQuestion {
  final String text;
  final List<String> options; // exactly 4
  final int correctIndex;
  // Optional Hindi version (bilingual tests) and answer-key explanation.
  // Old tests do not have these - they simply stay empty.
  final String textHi;
  final List<String> optionsHi; // empty, or exactly 4
  final String explanation;
  final String explanationHi;
  // Reasoning only (optional): the Directions / puzzle information that
  // several questions share. Every question of the group carries its own
  // copy, so each question stays independent. Other subjects leave it empty.
  final String passage;
  final String passageHi;
  // Optional DI graph / table picture (https link). Shared by every question of
  // the same DI group, like the directions text. Works for Quant and Reasoning.
  final String passageImage;

  MockQuestion({
    required this.text,
    required this.options,
    required this.correctIndex,
    this.textHi = '',
    this.optionsHi = const [],
    this.explanation = '',
    this.explanationHi = '',
    this.passage = '',
    this.passageHi = '',
    this.passageImage = '',
  });

  factory MockQuestion.fromMap(Map<String, dynamic> m) => MockQuestion(
        text: m['text'] ?? '',
        options: List<String>.from(m['options'] ?? []),
        correctIndex: (m['correctIndex'] as num?)?.toInt() ?? 0,
        textHi: m['textHi'] ?? '',
        optionsHi: List<String>.from(m['optionsHi'] ?? []),
        explanation: m['explanation'] ?? '',
        explanationHi: m['explanationHi'] ?? '',
        passage: m['passage'] ?? '',
        passageHi: m['passageHi'] ?? '',
        passageImage: m['passageImage'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'text': text,
        'options': options,
        'correctIndex': correctIndex,
        if (textHi.isNotEmpty) 'textHi': textHi,
        if (optionsHi.isNotEmpty) 'optionsHi': optionsHi,
        if (explanation.isNotEmpty) 'explanation': explanation,
        if (explanationHi.isNotEmpty) 'explanationHi': explanationHi,
        if (passage.isNotEmpty) 'passage': passage,
        if (passageHi.isNotEmpty) 'passageHi': passageHi,
        if (passageImage.isNotEmpty) 'passageImage': passageImage,
      };
}

// Home-screen auto-scroll banner (16:9 image, optional tap-through link).
// Ordered by `order` (lower first) so admin can control slide sequence —
// new banners get the next integer automatically (see addBanner()).
class BannerModel {
  final String id;
  final String imageUrl;
  final String? linkUrl;
  // If set, tapping the banner opens THIS paid batch's payment page
  // ("Pay & Get") instead of an external link.
  final String? batchId;
  final int order;
  final DateTime? createdAt;

  BannerModel({required this.id, required this.imageUrl, this.linkUrl, this.batchId, this.order = 0, this.createdAt});

  factory BannerModel.fromMap(String id, Map<String, dynamic> m) => BannerModel(
        id: id,
        imageUrl: m['imageUrl'] ?? '',
        linkUrl: (m['linkUrl'] as String?)?.trim().isNotEmpty == true ? m['linkUrl'] : null,
        batchId: (m['batchId'] as String?)?.trim().isNotEmpty == true ? (m['batchId'] as String).trim() : null,
        order: (m['order'] as num?)?.toInt() ?? 0,
        createdAt: _dt(m['createdAt']),
      );
}

// Backs the `appConfig/main` document. Defaults below are used until the
// admin edits something in the Branding tab.
// IMPORTANT: check the UPI ID below (and the links) in Admin > Branding
// before going live — 'yshpay@upi' is only a placeholder.
/// Home screen sections the admin can re-order (Admin > Branding > Home sections order).
/// The list below is also the DEFAULT order (same as before this feature existed).
const List<String> kHomeSectionIds = ['grid_tiles', 'social', 'streak', 'daily_gyan', 'youtube'];
const Map<String, String> kHomeSectionTitles = {
  'grid_tiles': '🔲 Home Grids (15 Tiles)',
  'social': '📣 Social Banner',
  'streak': '🔥 XP & Streak Card',
  'daily_gyan': '📖 Word of the Day',
  'youtube': '▶️ YouTube Videos',
};

class AppConfigModel {
  final String? logoUrl;
  final String appName;
  final String tagline;
  final String upiId;
  final String telegramUrl;
  final String paymentTelegramUrl;
  // Gmail address where students can send the payment screenshot if they have no Telegram.
  final String paymentEmail;
  final String whatsappUrl;
  final String youtubeUrl;
  // Order of the Home sections chosen by the admin (null = default order).
  final List<String>? homeSectionOrder;

  /// Saved order made safe: unknown ids are dropped, and any section missing
  /// from the saved list (e.g. one added in a later app update) is added at the end.
  List<String> get homeOrder {
    final out = <String>[];
    for (final id in homeSectionOrder ?? const <String>[]) {
      if (kHomeSectionIds.contains(id) && !out.contains(id)) out.add(id);
    }
    for (final id in kHomeSectionIds) {
      if (!out.contains(id)) out.add(id);
    }
    return out;
  }

  const AppConfigModel({
    this.logoUrl,
    this.appName = 'Yash Study Hub',
    this.tagline = 'COMPETITIVE EXAM PREP',
    this.upiId = 'yshpay@upi',
    this.telegramUrl = 'https://t.me/YashStudyHub',
    this.paymentTelegramUrl = 'https://t.me/YSHinfo',
    this.paymentEmail = 'officialteamysh@gmail.com',
    this.whatsappUrl = 'https://whatsapp.com/channel/0029VbCnzSvKmCPLxoMBuk33',
    this.youtubeUrl = 'https://www.youtube.com/c/YashStudyHub',
    this.homeSectionOrder,
  });

  factory AppConfigModel.fromMap(Map<String, dynamic>? m) {
    const d = AppConfigModel();
    if (m == null) return d;
    return AppConfigModel(
      logoUrl: m['logoUrl'],
      appName: (m['appName'] as String?)?.trim().isNotEmpty == true ? m['appName'] : d.appName,
      tagline: (m['tagline'] as String?)?.trim().isNotEmpty == true ? m['tagline'] : d.tagline,
      upiId: (m['upiId'] as String?)?.trim().isNotEmpty == true ? m['upiId'] : d.upiId,
      telegramUrl: (m['telegramUrl'] as String?)?.trim().isNotEmpty == true ? m['telegramUrl'] : d.telegramUrl,
      paymentTelegramUrl: (m['paymentTelegramUrl'] as String?)?.trim().isNotEmpty == true ? m['paymentTelegramUrl'] : d.paymentTelegramUrl,
      paymentEmail: (m['paymentEmail'] as String?)?.trim().isNotEmpty == true ? (m['paymentEmail'] as String).trim() : d.paymentEmail,
      whatsappUrl: (m['whatsappUrl'] as String?)?.trim().isNotEmpty == true ? m['whatsappUrl'] : d.whatsappUrl,
      youtubeUrl: (m['youtubeUrl'] as String?)?.trim().isNotEmpty == true ? m['youtubeUrl'] : d.youtubeUrl,
      homeSectionOrder: m['homeSectionOrder'] is List ? (m['homeSectionOrder'] as List).whereType<String>().toList() : null,
    );
  }

  Map<String, dynamic> toMap() => {
        if (logoUrl != null) 'logoUrl': logoUrl,
        'appName': appName,
        'tagline': tagline,
        'upiId': upiId,
        'telegramUrl': telegramUrl,
        'paymentTelegramUrl': paymentTelegramUrl,
        'paymentEmail': paymentEmail,
        'whatsappUrl': whatsappUrl,
        'youtubeUrl': youtubeUrl,
        if (homeSectionOrder != null) 'homeSectionOrder': homeSectionOrder,
      };

  AppConfigModel copyWith({String? logoUrl, String? appName, String? tagline, String? upiId, String? telegramUrl, String? paymentTelegramUrl, String? paymentEmail, String? whatsappUrl, String? youtubeUrl, List<String>? homeSectionOrder}) =>
      AppConfigModel(
        logoUrl: logoUrl ?? this.logoUrl,
        appName: appName ?? this.appName,
        tagline: tagline ?? this.tagline,
        upiId: upiId ?? this.upiId,
        telegramUrl: telegramUrl ?? this.telegramUrl,
        paymentTelegramUrl: paymentTelegramUrl ?? this.paymentTelegramUrl,
        paymentEmail: paymentEmail ?? this.paymentEmail,
        whatsappUrl: whatsappUrl ?? this.whatsappUrl,
        youtubeUrl: youtubeUrl ?? this.youtubeUrl,
        homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
      );
}

// A saved mock-test attempt. Powers the admin "Attempts" viewer.
// The time is stored in the `submittedAt` field (same name is read back here).
class MockTestAttemptModel {
  final String id;
  final String mockTestId;
  final String mockTestTitle;
  final String studentEmail; // email, or the name the student typed, or "anonymous"
  final String studentName; // profile name; empty for attempts saved before names were stored
  final String subject; // subject folder of the test ("Maths"), empty if the test has none
  final String folderId; // exam folder of the test
  final String examName; // exam folder name ("SSC CGL"), filled in by the admin Attempts tab, not stored
  final int score;
  final int total;
  final DateTime? submittedAt;

  MockTestAttemptModel({
    required this.id,
    required this.mockTestId,
    required this.mockTestTitle,
    required this.studentEmail,
    required this.score,
    required this.total,
    this.studentName = '',
    this.subject = '',
    this.folderId = '',
    this.examName = '',
    this.submittedAt,
  });

  /// Same attempt with the subject / exam folder filled in (old attempts did not store them).
  MockTestAttemptModel withContext({required String folderId, required String subject, required String examName}) => MockTestAttemptModel(
        id: id,
        mockTestId: mockTestId,
        mockTestTitle: mockTestTitle,
        studentEmail: studentEmail,
        studentName: studentName,
        subject: subject,
        folderId: folderId,
        examName: examName,
        score: score,
        total: total,
        submittedAt: submittedAt,
      );

  factory MockTestAttemptModel.fromMap(String id, Map<String, dynamic> m) => MockTestAttemptModel(
        id: id,
        mockTestId: m['mockTestId'] ?? '',
        mockTestTitle: m['mockTestTitle'] ?? '',
        studentEmail: m['studentEmail'] ?? 'anonymous',
        studentName: (m['studentName'] ?? '').toString().trim(),
        subject: (m['subject'] ?? '').toString().trim(),
        folderId: (m['folderId'] ?? '').toString(),
        score: (m['score'] as num?)?.toInt() ?? 0,
        total: (m['total'] as num?)?.toInt() ?? 0,
        submittedAt: _dt(m['submittedAt']),
      );
}

class MockTestModel {
  final String id;
  final String folderId;
  final String title;
  final List<MockQuestion> questions;
  final DateTime? createdAt;
  // Exam settings chosen by the admin for each test. Old tests have no such
  // fields, so they default to: no timer, +1 per correct, no negative marking.
  final int durationMinutes; // 0 = no timer (old tests)
  final double marksPerQuestion;
  final double negativeMarks; // cut for every wrong answer (0 = none)
  // Optional subject folder INSIDE the exam folder (e.g. "Maths", "Reasoning").
  // Old tests have no subject (empty) - they simply show directly in the exam folder.
  final String subject;
  // Prelims / Mains category chosen by the admin: '' (none), 'prelims' or 'mains'.
  // Old tests have none, so they keep showing exactly where they were.
  final String examStage;
  final int? order;

  MockTestModel({
    required this.id,
    required this.folderId,
    required this.title,
    required this.questions,
    this.createdAt,
    this.durationMinutes = 0,
    this.marksPerQuestion = 1,
    this.negativeMarks = 0,
    this.subject = '',
    this.examStage = '',
    this.order,
  });

  factory MockTestModel.fromMap(String id, Map<String, dynamic> m) => MockTestModel(
        id: id,
        folderId: m['folderId'] ?? '',
        title: m['title'] ?? '',
        questions: ((m['questions'] ?? []) as List).map((q) => MockQuestion.fromMap(Map<String, dynamic>.from(q))).toList(),
        createdAt: _dt(m['createdAt']),
        durationMinutes: (m['durationMinutes'] as num?)?.toInt() ?? 0,
        marksPerQuestion: (m['marksPerQuestion'] as num?)?.toDouble() ?? 1,
        negativeMarks: (m['negativeMarks'] as num?)?.toDouble() ?? 0,
        subject: (m['subject'] ?? '').toString().trim(),
        examStage: normalizeMockStage(m['examStage']),
        order: _optInt(m['order']),
      );

  Map<String, dynamic> toMap() => {
        'folderId': folderId,
        'title': title,
        'questions': questions.map((q) => q.toMap()).toList(),
        'durationMinutes': durationMinutes,
        'marksPerQuestion': marksPerQuestion,
        'negativeMarks': negativeMarks,
        'subject': subject.trim(),
        'examStage': normalizeMockStage(examStage),
      };
}

/// Prelims / Mains categories of a mock test ('' = no category).
const String kStagePrelims = 'prelims';
const String kStageMains = 'mains';

String normalizeMockStage(dynamic v) {
  final s = (v ?? '').toString().trim().toLowerCase();
  return (s == kStagePrelims || s == kStageMains) ? s : '';
}

String mockStageLabel(String stage) => stage == kStagePrelims ? 'Prelims' : (stage == kStageMains ? 'Mains' : '');
String mockStageEmoji(String stage) => stage == kStagePrelims ? '🎯' : (stage == kStageMains ? '✍️' : '📝');

/// Result of [splitMockTestsByStage].
class MockStageSplit {
  final List<MockTestModel> prelims;
  final List<MockTestModel> mains;
  final List<MockTestModel> none; // tests with no Prelims / Mains category
  MockStageSplit(this.prelims, this.mains, this.none);

  /// Prelims / Mains folders only appear when at least one test has a category.
  bool get hasStages => prelims.isNotEmpty || mains.isNotEmpty;
}

MockStageSplit splitMockTestsByStage(List<MockTestModel> tests) {
  final p = <MockTestModel>[], m = <MockTestModel>[], n = <MockTestModel>[];
  for (final t in tests) {
    if (t.examStage == kStagePrelims) {
      p.add(t);
    } else if (t.examStage == kStageMains) {
      m.add(t);
    } else {
      n.add(t);
    }
  }
  return MockStageSplit(p, m, n);
}

/// "Maths" and " maths " are the same subject.
String mockSubjectKey(String s) => s.trim().toLowerCase();

class MockSubjectGroup {
  final String name; // as the admin typed it (first spelling seen)
  final List<MockTestModel> tests;
  MockSubjectGroup(this.name, this.tests);
}

/// Result of [groupMockTestsBySubject].
class MockSubjectSplit {
  final List<MockSubjectGroup> groups; // subject folders (order of first test)
  final List<MockTestModel> ungrouped; // tests with no subject
  MockSubjectSplit(this.groups, this.ungrouped);
}

/// Splits one exam folder's tests into subject folders + tests without a subject.
MockSubjectSplit groupMockTestsBySubject(List<MockTestModel> tests) {
  final byKey = <String, MockSubjectGroup>{};
  final ungrouped = <MockTestModel>[];
  for (final t in tests) {
    final key = mockSubjectKey(t.subject);
    if (key.isEmpty) {
      ungrouped.add(t);
    } else {
      byKey.putIfAbsent(key, () => MockSubjectGroup(t.subject.trim(), <MockTestModel>[])).tests.add(t);
    }
  }
  return MockSubjectSplit(byKey.values.toList(), ungrouped);
}

/// Splits a nested subject path like "Quant / Speed Maths" into ["Quant", "Speed Maths"].
/// Plain subjects like "Maths" become ["Maths"]; empty subjects become [].
List<String> splitMockSubjectPath(String subject) =>
    subject.split('/').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

/// Groups tests at a given nested subject folder [path].
/// - Tests whose subject path matches [path] exactly go into `ungrouped` (shown directly at this level).
/// - Tests deeper than [path] are grouped into child folders by their next segment.
MockSubjectSplit groupMockTestsAtPath(List<MockTestModel> tests, List<String> path) {
  final prefixKeys = path.map(mockSubjectKey).toList();
  final depth = prefixKeys.length;
  final byKey = <String, MockSubjectGroup>{};
  final direct = <MockTestModel>[];

  for (final t in tests) {
    final segs = splitMockSubjectPath(t.subject);
    if (segs.length < depth) continue;
    var matches = true;
    for (var i = 0; i < depth; i++) {
      if (mockSubjectKey(segs[i]) != prefixKeys[i]) {
        matches = false;
        break;
      }
    }
    if (!matches) continue;
    if (segs.length == depth) {
      direct.add(t);
    } else {
      final seg = segs[depth];
      final key = mockSubjectKey(seg);
      byKey.putIfAbsent(key, () => MockSubjectGroup(seg, <MockTestModel>[])).tests.add(t);
    }
  }
  return MockSubjectSplit(byKey.values.toList(), direct);
}

/// Counts distinct direct child sub-folders inside a subject group at [nextDepth].
int countMockChildFolders(List<MockTestModel> tests, int nextDepth) {
  final keys = <String>{};
  for (final t in tests) {
    final segs = splitMockSubjectPath(t.subject);
    if (segs.length > nextDepth) keys.add(mockSubjectKey(segs[nextDepth]));
  }
  return keys.length;
}
