import 'package:shared_preferences/shared_preferences.dart';

/// Saved ayahs, kept as "sura:aya" strings in the phone's own storage.
class Bookmarks {
  static const String key = 'mushaf_bookmarks';

  static String ref(int sura, int aya) => '$sura:$aya';

  static Future<List<String>> load() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(key) ?? <String>[];
  }

  static Future<List<String>> toggle(int sura, int aya) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(key) ?? <String>[];
    final r = ref(sura, aya);
    if (list.contains(r)) {
      list.remove(r);
    } else {
      list.add(r);
    }
    await p.setStringList(key, list);
    return list;
  }

  static Future<List<String>> remove(String r) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(key) ?? <String>[];
    list.remove(r);
    await p.setStringList(key, list);
    return list;
  }

  static (int, int)? parse(String r) {
    final parts = r.split(':');
    if (parts.length != 2) return null;
    final s = int.tryParse(parts[0]);
    final a = int.tryParse(parts[1]);
    if (s == null || a == null) return null;
    return (s, a);
  }
}
