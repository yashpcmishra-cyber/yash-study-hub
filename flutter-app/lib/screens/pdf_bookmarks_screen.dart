import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../services/pdf_bookmark_store.dart';

/// Saved PDF Page Bookmarks & Margin Notes screen (0 Firestore calls).
class PdfBookmarksScreen extends StatefulWidget {
  const PdfBookmarksScreen({super.key});

  @override
  State<PdfBookmarksScreen> createState() => _PdfBookmarksScreenState();
}

class _PdfBookmarksScreenState extends State<PdfBookmarksScreen> {
  List<PdfBookmarkItem> _items = <PdfBookmarkItem>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await PdfBookmarkStore.all();
    if (mounted) setState(() => _items = list);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🔖 PDF Page Bookmarks')),
      body: _items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Abhi koi PDF page bookmark save nahi hai.\nKisi bhi PDF ko khol kar upar 🔖 icon par tap karein.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppC.muted, fontSize: 13.5, height: 1.5),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final x = _items[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(color: AppC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppC.line)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('📄 ${x.title}', style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 14))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: AppC.accent.withOpacity(0.14), borderRadius: BorderRadius.circular(20)),
                            child: Text('Page ${x.page}', style: TextStyle(color: AppC.accent, fontWeight: FontWeight.bold, fontSize: 11.5)),
                          ),
                        ],
                      ),
                      if (x.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(x.note, style: TextStyle(color: AppC.text70, fontSize: 13)),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            await PdfBookmarkStore.delete(x.id);
                            _load();
                          },
                          icon: Icon(Icons.delete_outline, color: AppC.red, size: 18),
                          label: Text('Delete', style: TextStyle(color: AppC.red)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
