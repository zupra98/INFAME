import 'dart:convert';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:shared_preferences/shared_preferences.dart';

/// Where the user was when the app last ran: the queue, the track inside it and
/// how far into that track playback had reached.
///
/// Android closing the app used to cost all of this, so reopening started from
/// nothing. The record is deliberately a plain map of strings so it survives
/// both Drive files and local files, and so an older or truncated entry can be
/// dropped instead of crashing the launch.
class PlaybackCheckpoint {
  const PlaybackCheckpoint({
    required this.queue,
    required this.index,
    required this.positionMs,
    this.shuffle = false,
    this.repeatOne = false,
    this.coverUrl,
  });

  static const String prefsKey = 'musix_playback_checkpoint_v1';

  /// Tracks that need a download when resumed at the very start.
  final List<drive.File> queue;
  final int index;
  final int positionMs;
  final bool shuffle;
  final bool repeatOne;
  final String? coverUrl;

  drive.File? get track =>
      index >= 0 && index < queue.length ? queue[index] : null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'queue': queue.map(_encodeTrack).toList(),
        'index': index,
        'positionMs': positionMs,
        'shuffle': shuffle,
        'repeatOne': repeatOne,
        if ((coverUrl ?? '').trim().isNotEmpty) 'coverUrl': coverUrl,
      };

  static PlaybackCheckpoint? fromJson(Map<String, dynamic> json) {
    final rawQueue = json['queue'];
    if (rawQueue is! List) return null;

    final queue = <drive.File>[];
    for (final entry in rawQueue) {
      if (entry is! Map) continue;
      final file = _decodeTrack(Map<String, dynamic>.from(entry));
      if (file != null) queue.add(file);
    }
    if (queue.isEmpty) return null;

    var index = (json['index'] as num?)?.toInt() ?? 0;
    if (index < 0 || index >= queue.length) index = 0;

    final position = (json['positionMs'] as num?)?.toInt() ?? 0;

    return PlaybackCheckpoint(
      queue: queue,
      index: index,
      positionMs: position < 0 ? 0 : position,
      shuffle: json['shuffle'] == true,
      repeatOne: json['repeatOne'] == true,
      coverUrl: (json['coverUrl'] as String?)?.trim(),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, json.encode(toJson()));
  }

  static Future<PlaybackCheckpoint?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = json.decode(raw);
      if (decoded is! Map) return null;
      return fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
  }

  static Map<String, String> _encodeTrack(drive.File file) {
    final record = <String, String>{};
    void put(String key, String? value) {
      final text = (value ?? '').trim();
      if (text.isNotEmpty) record[key] = text;
    }

    put('id', file.id);
    put('name', file.name);
    put('mimeType', file.mimeType);
    put('size', file.size);
    put('modifiedTime', file.modifiedTime?.toIso8601String());
    put('thumbnailLink', file.thumbnailLink);
    put(
      'path',
      file.appProperties?['path'] ??
          file.appProperties?['localPath'] ??
          file.properties?['path'] ??
          file.properties?['localPath'],
    );
    put('source',
        file.appProperties?['source'] ?? file.properties?['source']);
    return record;
  }

  static drive.File? _decodeTrack(Map<String, dynamic> json) {
    String text(String key) => (json[key] ?? '').toString().trim();

    final id = text('id');
    final name = text('name');
    if (id.isEmpty && name.isEmpty) return null;

    String? optional(String key) => text(key).isEmpty ? null : text(key);

    final file = drive.File()
      ..id = optional('id')
      ..name = optional('name')
      ..mimeType = optional('mimeType')
      ..size = optional('size')
      ..thumbnailLink = optional('thumbnailLink');

    final modified = text('modifiedTime');
    if (modified.isNotEmpty) {
      file.modifiedTime = DateTime.tryParse(modified);
    }

    final path = text('path');
    final source = text('source');
    if (path.isNotEmpty || source.isNotEmpty) {
      final properties = <String, String>{
        if (path.isNotEmpty) 'path': path,
        if (source.isNotEmpty) 'source': source,
      };
      // Local tracks are recognised from either map, so both are restored the
      // same way they are built when the folder is imported.
      file.appProperties = Map<String, String>.from(properties);
      file.properties = Map<String, String>.from(properties);
    }

    return file;
  }
}
