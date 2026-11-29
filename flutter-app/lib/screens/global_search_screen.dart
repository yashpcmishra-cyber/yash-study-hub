import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../models/models.dart';
import '../services/notes_store.dart';
import 'batch_detail_screen.dart';
import 'mock_test_list_screen.dart';
import 'notes_screen.dart';
import 'pdf_folder_screen.dart';
import 'video_folder_screen.dart';

/// Global Search / खोजें (Web YSH PLUS `ySearch`).
/// Batches, videoFolders, pdfFolders, mockTestFolders (30 min memory cache) + local My Notes.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  static List<_SearchEntry>? _remoteCache;
  static DateTime? _remoteCacheAt;

  final _ctrl = TextEditingController();
  bool _loading = true;
  List<_SearchEntry> _all = <_SearchEntry>[];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _safeGet(String col) async {
    try {
      final snap = await FirebaseFirestore.instance.collection(col).limit(100).get();
      return snap.docs;
    } catch (_) {
      return <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    }
  }

  Future<void> _load() async {
    final now = DateTime.now();
    List<_SearchEntry> remote;
    if (_remoteCache != null &&
        _remoteCacheAt != null &&
        now.difference(_remoteCacheAt!) < const Duration(minutes: 30)) {
      remote = _remoteCache!;
    } else {
      final results = await Future.wait([
        _safeGet('batches'),
        _safeGet('videoFolders'),
        _safeGet('pdfFolders'),
        _safeGet('mockTestFolders'),
      ]);
      final list = <_SearchEntry>[];
      for (final d in results[0]) {
        final data = d.data();
        if (data['active'] == false) continue;
        final b = BatchModel.fromMap(d.id, data);
        if (b.title.trim().isNotEmpty) {
          list.add(_SearchEntry(emoji: '🎓', title: b.title, kind: 'Batch', payload: b));
        }
      }
      for (final d in results[1]) {
        final vf = VideoFolderModel.fromMap(d.id, d.data());
        if (vf.name.trim().isNotEmpty) {
          list.add(_SearchEntry(emoji: '🎬', title: vf.name, kind: 'Videos', payload: vf));
        }
      }
      for (final d in results[2]) {
        final pf = PdfFolderModel.fromMap(d.id, d.data());
        if (pf.name.trim().isNotEmpty) {
          list.add(_SearchEntry(emoji: '📚', title: pf.name, kind: 'PDFs', payload: pf));
        }
      }
      for (final d in results[3]) {
        final mf = MockTestFolderModel.fromMap(d.id, d.data());
        if (mf.examName.trim().isNotEmpty) {
          list.add(_SearchEntry(emoji: '📝', title: mf.examName, kind: 'Mock Tests', payload: mf));
        }
      }
      _remoteCache = list;
      _remoteCacheAt = now;
      remote = list;
    }

    final notes = await NotesStore.all();
    final noteEntries = notes
        .where((n) => n.title.trim().isNotEmpty)
        .map((n) => _SearchEntry(emoji: '🗒️', title: n.title, kind: 'My Note', payload: n))
        .toList();

    if (!mounted) return;
    setState(() {
      _all = <_SearchEntry>[...remote, ...noteEntries];
      _loading = false;
    });
  }

  void _open(_SearchEntry e) {
    final p = e.payload;
    Widget? dest;
    if (p is BatchModel) {
      dest = BatchDetailScreen(batch: p);
    } else if (p is VideoFolderModel) {
      dest = VideoFolderScreen(folder: p);
    } else if (p is PdfFolderModel) {
      dest = PdfFolderScreen(folder: p);
    } else if (p is MockTestFolderModel) {
      dest = MockTestListScreen(folder: p);
    } else if (p is NoteItem) {
      dest = NoteEditScreen(note: p);
    }
    if (dest != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => dest!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matches = q.isEmpty
        ? const <_SearchEntry>[]
        : _all.where((e) => e.title.toLowerCase().contains(q)).take(40).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Search / खोजें')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: TextField(
              controller: _ctrl,
              autofocus: true,
              style: TextStyle(color: AppC.text),
              decoration: InputDecoration(
                hintText: 'Search everything / सब कुछ खोजें',
                hintStyle: TextStyle(color: AppC.muted),
                prefixIcon: Icon(Icons.search, color: AppC.muted),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(Icons.clear, color: AppC.muted),
                        onPressed: () {
                          _ctrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: AppC.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : q.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Batch, video folder, PDF folder, mock test ya apne notes ka naam likhein.\nनाम लिखकर खोजें।',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppC.muted, fontSize: 13, height: 1.45),
                        ),
                      )
                    : matches.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Kuch nahi mila / कुछ नहीं मिला।',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppC.muted, fontSize: 13.5),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                            itemCount: matches.length,
                            itemBuilder: (context, i) {
                              final item = matches[i];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: AppC.card,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppC.line),
                                ),
                                child: ListTile(
                                  onTap: () => _open(item),
                                  leading: Text(item.emoji, style: const TextStyle(fontSize: 22)),
                                  title: Text(item.title, style: TextStyle(color: AppC.text, fontWeight: FontWeight.w600)),
                                  subtitle: Text(item.kind, style: TextStyle(color: AppC.muted, fontSize: 12)),
                                  trailing: Icon(Icons.chevron_right, color: AppC.muted),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _SearchEntry {
  final String emoji;
  final String title;
  final String kind;
  final Object payload;

  const _SearchEntry({
    required this.emoji,
    required this.title,
    required this.kind,
    required this.payload,
  });
}
