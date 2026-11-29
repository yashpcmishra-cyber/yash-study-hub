import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Current Affairs one-liners ke liye thumbnail images (Web YSH PLUS 4 jaisa).
/// 0 Firestore reads / writes: sirf item ka apna https imageUrl ya Wikipedia thumbnail
/// fetch karke SharedPreferences me cache karta hai (max 500 entries).
class CaImageService {
  CaImageService._();

  static const String _kPrefOn = 'ysh_ca_pics_on';
  static const String _kPrefCache = 'ysh_ca_img_cache';

  static const Set<String> _stop = <String>{
    'India', 'Indian', 'The', 'On', 'In', 'A', 'An', 'As', 'At', 'New',
    'Union', 'Government', 'Centre', 'Ministry', 'Minister', 'State', 'States',
    'Prime', 'President', 'Chief', 'Today', 'Day', 'World', 'National',
    'International', 'Mission', 'Scheme', 'Bank', 'Cabinet', 'Supreme',
    'Court', 'Committee', 'Commission', 'Report', 'Index', 'Year', 'Week',
    'Month', 'First', 'Second', 'Global', 'Asia', 'Asian', 'Govt', 'PM',
    'CM', 'MoU', 'MoUs', 'FY', 'Rs', 'Also', 'Over', 'After', 'Before',
  };

  static final RegExp _candRe = RegExp(
    r"[A-Z][\w.&'-]*(?:\s+(?:of|for|and|the|in|de)\s+[A-Z][\w.&'-]*|\s+[A-Z][\w.&'-]*){0,4}",
  );
  static final RegExp _acronymRe = RegExp(r'^[A-Z]{2,8}$');

  static Map<String, String>? _memCache;
  static final Map<String, Future<String>> _inFlight = <String, Future<String>>{};

  static Future<bool> isEnabled() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(_kPrefOn) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kPrefOn, value);
    } catch (_) {}
  }

  /// Proper-noun candidate nikalta hai (Web `yCaCand` ka exact logic).
  static String candidateFor(String text) {
    if (text.isEmpty) return '';
    String best = '';
    int bestLen = 0;
    for (final m in _candRe.allMatches(text)) {
      final c = (m.group(0) ?? '').trim();
      if (c.isEmpty) continue;
      final words = c.split(RegExp(r'\s+'));
      if (words.length == 1 && (_stop.contains(c) || c.length < 3)) continue;
      if (words.every(_stop.contains)) continue;
      if (words.length > bestLen) {
        best = c;
        bestLen = words.length;
      }
    }
    return best.length > 60 ? best.substring(0, 60) : best;
  }

  static Future<Map<String, String>> _loadCache() async {
    if (_memCache != null) return _memCache!;
    final out = <String, String>{};
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kPrefCache);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            out[k.toString()] = (v ?? '').toString();
          });
        }
      }
    } catch (_) {}
    _memCache = out;
    return out;
  }

  static Future<void> _saveCache(Map<String, String> cache) async {
    try {
      if (cache.length > 500) {
        final keys = cache.keys.take(100).toList();
        for (final k in keys) {
          cache.remove(k);
        }
      }
      final p = await SharedPreferences.getInstance();
      await p.setString(_kPrefCache, jsonEncode(cache));
    } catch (_) {}
  }

  /// Wikipedia pageimages thumbnail URL laata hai (cached).
  static Future<String> fetchThumbnail(String query) async {
    final q = query.trim();
    if (q.isEmpty) return '';
    final key = q.toLowerCase();
    final cache = await _loadCache();
    if (cache.containsKey(key)) return cache[key] ?? '';

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final fut = _fetchFromWiki(q, key, cache);
    _inFlight[key] = fut;
    try {
      return await fut;
    } finally {
      _inFlight.remove(key);
    }
  }

  static Future<String> _fetchFromWiki(String q, String key, Map<String, String> cache) async {
    String url = '';
    try {
      final uri = Uri.https('en.wikipedia.org', '/w/api.php', <String, String>{
        'action': 'query',
        'format': 'json',
        'origin': '*',
        'redirects': '1',
        'generator': 'search',
        'gsrlimit': '1',
        'gsrnamespace': '0',
        'prop': 'pageimages',
        'piprop': 'thumbnail',
        'pithumbsize': '300',
        'gsrsearch': q,
      });
      final resp = await http.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map) {
          final queryMap = decoded['query'];
          if (queryMap is Map && queryMap['pages'] is Map) {
            final pages = queryMap['pages'] as Map;
            if (pages.isNotEmpty) {
              final first = pages.values.first;
              if (first is Map) {
                final thumb = first['thumbnail'];
                final src = thumb is Map ? (thumb['source'] ?? '').toString() : '';
                if (src.startsWith('https://')) {
                  final titleLow = (first['title'] ?? '').toString().toLowerCase();
                  final tokens = key.split(RegExp(r'\W+')).where((w) => w.length > 2);
                  if (_acronymRe.hasMatch(q) || tokens.any(titleLow.contains)) {
                    url = src;
                  }
                }
              }
            }
          }
        }
      }
    } catch (_) {
      return '';
    }
    cache[key] = url;
    await _saveCache(cache);
    return url;
  }
}
