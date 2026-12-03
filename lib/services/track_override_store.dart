import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Track titles and artists chosen from a metadata source (Discogs,
/// MusicBrainz).
///
/// These are deliberately *not* written into the tag cache: a tag cache entry
/// claims "this is what the file says", and a chosen title is not. Keeping
/// them apart means a rescan can never mistake one for the other, and clearing
/// the tag cache does not throw away the user's choice.
class TrackOverrideStore {
  static const String prefsKey = 'musix_track_overrides_v1';

  static Map<String, Map<String, String>> _overrides = {};
  static bool _loaded = false;

  static int get count => _overrides.length;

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
          if (fieldKey is String && fieldValue is String) {
            fields[fieldKey] = fieldValue;
          }
        });
        if (fields.isNotEmpty) parsed[key] = fields;
      });
      _overrides = parsed;
    } catch (_) {}
  }

  static Map<String, String>? forTrack(String trackId) {
    final id = trackId.trim();
    if (id.isEmpty || _overrides.isEmpty) return null;
    final override = _overrides[id];
    return override == null || override.isEmpty ? null : override;
  }

  static Map<String, String> merge(String trackId, Map<String, String> base) {
    final override = forTrack(trackId);
    if (override == null) return base;
    return <String, String>{...base, ...override};
  }

  static Future<void> putAll(Map<String, Map<String, String>> values) async {
    if (values.isEmpty) return;
    _loaded = true;
    values.forEach((trackId, fields) {
      final id = trackId.trim();
      if (id.isEmpty || fields.isEmpty) return;
      _overrides[id] = <String, String>{...fields};
    });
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
