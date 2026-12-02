import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';

class PdfBookmarkItem {
  final String id;
  final String title;
  final String page;
  final String note;
  final int atMs;

  const PdfBookmarkItem({
    required this.id,
    required this.title,
    required this.page,
    required this.note,
    required this.atMs,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'page': page,
        'note': note,
        'at': atMs,
      };

  static PdfBookmarkItem? fromMap(dynamic m) {
    if (m is! Map) return null;
    final id = (m['id'] ?? '').toString();
    final title = (m['title'] ?? '').toString();
    if (id.isEmpty || title.isEmpty) return null;
    return PdfBookmarkItem(
      id: id,
      title: title,
      page: (m['page'] ?? '—').toString(),
      note: (m['note'] ?? '').toString(),
      atMs: (m['at'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 100% local SharedPreferences store for PDF Page Bookmarks & Margin Notes (0 Firestore calls).
class PdfBookmarkStore {
  PdfBookmarkStore._();

  static const String _key = 'ysh_pdf_bookmarks_v1';

  static Future<List<PdfBookmarkItem>> all() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return <PdfBookmarkItem>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <PdfBookmarkItem>[];
      final list = <PdfBookmarkItem>[];
      for (final item in decoded) {
        final b = PdfBookmarkItem.fromMap(item);
        if (b != null) list.add(b);
      }
      list.sort((a, b) => b.atMs.compareTo(a.atMs));
      return list;
    } catch (_) {
      return <PdfBookmarkItem>[];
    }
  }

  static Future<void> save({
    required String title,
    required String page,
    required String note,
  }) async {
    final list = await all();
    list.removeWhere((x) => x.title == title);
    list.insert(
      0,
      PdfBookmarkItem(
        id: 'pm_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        page: page.trim().isEmpty ? '—' : page.trim(),
        note: note.trim(),
        atMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    final capped = list.take(100).map((e) => e.toMap()).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(capped));
  }

  static Future<void> delete(String id) async {
    final list = await all();
    list.removeWhere((x) => x.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(list.map((e) => e.toMap()).toList()));
  }

  static Future<void> showSaveDialog(BuildContext context, {required String title}) async {
    final existingList = await all();
    PdfBookmarkItem? existing;
    for (final x in existingList) {
      if (x.title == title) {
        existing = x;
        break;
      }
    }
    if (!context.mounted) return;
    final pageCtrl = TextEditingController(text: existing == null || existing.page == '—' ? '' : existing.page);
    final noteCtrl = TextEditingController(text: existing?.note ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppC.card,
        title: Text('🔖 Save PDF Bookmark', style: TextStyle(color: AppC.text, fontSize: 16, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: AppC.muted, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 10),
              TextField(
                controller: pageCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(color: AppC.text),
                decoration: InputDecoration(
                  labelText: 'Page Number (e.g. 14)',
                  labelStyle: TextStyle(color: AppC.muted),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                maxLength: 250,
                style: TextStyle(color: AppC.text),
                decoration: InputDecoration(
                  labelText: 'Quick Note (e.g. Important Polity Articles)',
                  labelStyle: TextStyle(color: AppC.muted),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (pageCtrl.text.trim().isEmpty && noteCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await save(title: title, page: pageCtrl.text, note: noteCtrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🔖 PDF Page Bookmark saved!')),
        );
      }
    }
    pageCtrl.dispose();
    noteCtrl.dispose();
  }
}
