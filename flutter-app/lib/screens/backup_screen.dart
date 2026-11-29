import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart';

/// Local File Backup / बैकअप (Web YSH PLUS `yBackup`).
/// Streak, XP, notes, mistakes, syllabus, goals ko JSON file me export aur import karta hai.
/// Cloud me kuch save nahi hota — 0 Firestore reads / writes.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static final RegExp _skipKey = RegExp(r'^(ysh_fq_|ysh_fset_|ysh_fmIndex$|ysh_fmMeta$|ysh_timer_run_state|ysh_dl|ysh_ca_img_cache)');

  bool _busy = false;
  String _status = '';

  bool _shouldBackupKey(String k) {
    if (_skipKey.hasMatch(k)) return false;
    return k.startsWith('ysh') || k == 'theme_is_light';
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = '';
    });
    try {
      final p = await SharedPreferences.getInstance();
      final Map<String, dynamic> out = <String, dynamic>{};
      for (final k in p.getKeys()) {
        if (!_shouldBackupKey(k)) continue;
        final v = p.get(k);
        if (v is String && v.length >= 60000) continue;
        if (v is String || v is int || v is double || v is bool) {
          out[k] = v;
        } else if (v is List) {
          out[k] = v.map((e) => e.toString()).toList();
        }
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/study-hub-backup.json');
      await file.writeAsString(jsonEncode(out));
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'application/json')],
        subject: 'Yash Study Hub — Backup',
        text: 'Yash Study Hub local progress backup (${out.length} items).',
      );
      if (!mounted) return;
      setState(() => _status = 'File ready / save ho gayi ✅ (${out.length} items)');
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Export nahi ho paya: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = '';
    });
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['json'],
      );
      if (res == null || res.files.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final path = res.files.single.path;
      if (path == null || path.isEmpty) {
        if (mounted) {
          setState(() {
            _status = 'File read nahi ho payi.';
            _busy = false;
          });
        }
        return;
      }
      final raw = await File(path).readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        if (mounted) {
          setState(() {
            _status = 'File galat hai.';
            _busy = false;
          });
        }
        return;
      }
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (dc) => AlertDialog(
          backgroundColor: AppC.card,
          title: Text('Import backup?', style: TextStyle(color: AppC.text)),
          content: Text(
            'Local progress is file se replace hoga. Continue?',
            style: TextStyle(color: AppC.muted),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Import')),
          ],
        ),
      );
      if (ok != true) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final p = await SharedPreferences.getInstance();
      int applied = 0;
      for (final entry in decoded.entries) {
        final k = entry.key.toString();
        if (!_shouldBackupKey(k)) continue;
        final v = entry.value;
        if (v is String) {
          await p.setString(k, v);
          applied++;
        } else if (v is int) {
          await p.setInt(k, v);
          applied++;
        } else if (v is double) {
          await p.setDouble(k, v);
          applied++;
        } else if (v is bool) {
          await p.setBool(k, v);
          applied++;
        } else if (v is List) {
          await p.setStringList(k, v.map((e) => e.toString()).toList());
          applied++;
        }
      }
      await AppTheme.load();
      if (!mounted) return;
      setState(() => _status = 'Import ho gaya ✅ ($applied items restored). App restart karne par sab refresh ho jayega.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = 'File galat hai.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup / बैकअप')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppC.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '📁 File backup',
                  style: TextStyle(color: AppC.text, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'Streak, XP, notes, mistakes, syllabus, goals ki file apne phone mein save karein, aur naye phone mein import karein. Ye sirf aapke device ki file hai, cloud mein kuch save nahi hota.',
                  style: TextStyle(color: AppC.muted, fontSize: 13, height: 1.45),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _export,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Export file'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _import,
                        icon: const Icon(Icons.download),
                        label: const Text('Import file'),
                      ),
                    ),
                  ],
                ),
                if (_status.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_status, style: TextStyle(color: AppC.accent, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
