import 'dart:convert';

import 'package:hive_ce/hive.dart';

class OsvCache {
  OsvCache(this._box);
  final Box<String> _box;

  static const _ttlMs = 24 * 60 * 60 * 1000;

  /// Public so callers can pass it to [Hive.deleteBoxFromDisk].
  static const boxName = 'osv_cache_v1';

  static Future<OsvCache> open() async {
    final box = await Hive.openBox<String>(boxName);
    return OsvCache(box);
  }

  /// Opens a uniquely-named fresh box — used as a last-resort fallback when
  /// [boxName] is still locked by another OS process.
  static Future<OsvCache> openFresh() async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final box = await Hive.openBox<String>('${boxName}_$ts');
    return OsvCache(box);
  }

  String _key(String name, String version) => 'pub::$name::$version';

  Map<String, dynamic>? get(String name, String version) {
    final raw = _box.get(_key(name, version));
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final ts = decoded['_cachedAt'] as int? ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - ts > _ttlMs) return null;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  Future<void> put(String name, String version, Map<String, dynamic> response) async {
    final payload = {
      ...response,
      '_cachedAt': DateTime.now().millisecondsSinceEpoch,
    };
    await _box.put(_key(name, version), jsonEncode(payload));
  }

  Future<void> clear() => _box.clear();

  int get length => _box.length;
}
