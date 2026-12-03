part of '../main.dart';

/// User fixes for an artist: the real name and a hand-picked photo.
///
/// Keyed by the normalised artist key, not the display name, so renaming two
/// spellings to the same name merges them instead of creating a third entry.
class ArtistOverrideStore {
  static const String prefsKey = 'musix_artist_overrides_v1';

  static Map<String, Map<String, String>> _overrides = {};
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = json.decode(raw);
      if (decoded is! Map) return;

      final parsed = <String, Map<String, String>>{};
      decoded.forEach((key, value) {
        if (key is! String || value is! Map) return;
        final fields = <String, String>{};
        value.forEach((fieldKey, fieldValue) {
          if (fieldKey is String &&
              fieldValue is String &&
              fieldValue.trim().isNotEmpty) {
            fields[fieldKey] = fieldValue.trim();
          }
        });
        if (fields.isNotEmpty) parsed[key.trim()] = fields;
      });
      _overrides = parsed;
    } catch (_) {}
  }

  static Map<String, String>? forKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty || _overrides.isEmpty) return null;
    final value = _overrides[trimmed];
    return value == null || value.isEmpty ? null : value;
  }

  static String nameForKey(String key) => (forKey(key)?['name'] ?? '').trim();

  static String photoForKey(String key) => (forKey(key)?['photo'] ?? '').trim();

  static Future<void> setName(String key, String name) =>
      _put(key, 'name', name);

  static Future<void> setPhoto(String key, String photo) =>
      _put(key, 'photo', photo);

  static Future<void> _put(String key, String field, String value) async {
    final trimmedKey = key.trim();
    final trimmedValue = value.trim();
    if (trimmedKey.isEmpty) return;

    final fields = <String, String>{
      ...(_overrides[trimmedKey] ?? const <String, String>{}),
    };
    if (trimmedValue.isEmpty) {
      fields.remove(field);
    } else {
      fields[field] = trimmedValue;
    }

    if (fields.isEmpty) {
      _overrides.remove(trimmedKey);
    } else {
      _overrides[trimmedKey] = fields;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, json.encode(_overrides));
    } catch (_) {}
  }

  static Future<void> clear() async {
    _overrides = {};
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    } catch (_) {}
  }
}
