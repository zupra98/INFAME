import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// MusicBrainz asks for a meaningful User-Agent and at most one request a
/// second for the whole client. No token is needed.
const String musicBrainzUserAgent =
    'INFAME/1.0 +https://github.com/infame-musix';

/// Cover art for a MusicBrainz release, served by the Cover Art Archive.
String coverArtArchiveUrl(String releaseId, {bool thumbnail = false}) =>
    'https://coverartarchive.org/release/$releaseId/'
    '${thumbnail ? 'front-250' : 'front-500'}';

class MbReleaseSummary {
  final String id;
  final String title;
  final String artist;
  final String date;
  final String label;
  final int trackCount;
  final bool hasCover;

  const MbReleaseSummary({
    required this.id,
    required this.title,
    required this.artist,
    required this.date,
    required this.label,
    required this.trackCount,
    required this.hasCover,
  });

  String get year {
    final match = RegExp(r'\d{4}').firstMatch(date);
    return match?.group(0) ?? '';
  }

  factory MbReleaseSummary.fromJson(Map<String, dynamic> json) {
    final credits = _artistCredits(json['artist-credit']);
    final labels = json['label-info'];
    var label = '';
    if (labels is List && labels.isNotEmpty) {
      final first = labels.first;
      if (first is Map && first['label'] is Map) {
        label = ((first['label'] as Map)['name'] ?? '').toString().trim();
      }
    }
    return MbReleaseSummary(
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      artist: credits,
      date: (json['date'] ?? '').toString().trim(),
      label: label,
      trackCount: int.tryParse('${json['track-count'] ?? ''}') ?? 0,
      hasCover: json['cover-art-archive'] is Map &&
          (json['cover-art-archive'] as Map)['front'] == true,
    );
  }
}

class MbTrack {
  final String number;
  final String title;
  final String artist;
  final int? durationMs;

  const MbTrack({
    required this.number,
    required this.title,
    required this.artist,
    required this.durationMs,
  });

  factory MbTrack.fromJson(Map<String, dynamic> json) => MbTrack(
        number: (json['number'] ?? '').toString().trim(),
        title: (json['title'] ?? '').toString().trim(),
        artist: _artistCredits(json['artist-credit']),
        durationMs: json['length'] is num
            ? (json['length'] as num).toInt()
            : int.tryParse('${json['length'] ?? ''}'),
      );
}

class MbRelease {
  final String id;
  final String title;
  final String artist;
  final String date;
  final String genre;
  final List<MbTrack> tracks;

  const MbRelease({
    required this.id,
    required this.title,
    required this.artist,
    required this.date,
    required this.genre,
    required this.tracks,
  });

  String get year {
    final match = RegExp(r'\d{4}').firstMatch(date);
    return match?.group(0) ?? '';
  }

  factory MbRelease.fromJson(Map<String, dynamic> json) {
    final tracks = <MbTrack>[];
    final media = json['media'];
    if (media is List) {
      for (final medium in media) {
        if (medium is! Map) continue;
        final list = medium['tracks'];
        if (list is! List) continue;
        for (final entry in list) {
          if (entry is Map) {
            tracks.add(MbTrack.fromJson(Map<String, dynamic>.from(entry)));
          }
        }
      }
    }

    var genre = '';
    final genres = json['genres'];
    if (genres is List && genres.isNotEmpty) {
      final first = genres.first;
      if (first is Map) genre = (first['name'] ?? '').toString().trim();
    }
    if (genre.isEmpty) {
      final tags = json['tags'];
      if (tags is List) {
        for (final tag in tags) {
          if (tag is Map && tag['count'] != null) {
            genre = (tag['name'] ?? '').toString().trim();
            if (genre.isNotEmpty) break;
          }
        }
      }
    }

    return MbRelease(
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      artist: _artistCredits(json['artist-credit']),
      date: (json['date'] ?? '').toString().trim(),
      genre: genre,
      tracks: tracks.where((track) => track.title.isNotEmpty).toList(),
    );
  }
}

/// Minimal MusicBrainz client: release search and release detail.
class MusicBrainzClient {
  MusicBrainzClient({
    http.Client? client,
    this.minInterval = const Duration(milliseconds: 1100),
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  final Duration minInterval;
  final Duration timeout;
  final http.Client _client;

  DateTime? _lastRequest;

  Future<List<MbReleaseSummary>> searchReleases({
    required String album,
    String artist = '',
    int limit = 12,
  }) async {
    final cleanAlbum = _clean(album);
    final cleanArtist = _clean(artist);
    if (cleanAlbum.isEmpty) return const <MbReleaseSummary>[];

    final query = StringBuffer('release:"$cleanAlbum"');
    if (cleanArtist.isNotEmpty &&
        cleanArtist.toLowerCase() != 'unknown artist') {
      query.write(' AND artist:"$cleanArtist"');
    }

    final json = await _getJson('/ws/2/release', {
      'query': query.toString(),
      'fmt': 'json',
      'limit': '$limit',
    });
    if (json == null) return const <MbReleaseSummary>[];

    final releases = json['releases'];
    if (releases is! List) return const <MbReleaseSummary>[];

    final seen = <String>{};
    final results = <MbReleaseSummary>[];
    for (final entry in releases) {
      if (entry is! Map) continue;
      final summary =
          MbReleaseSummary.fromJson(Map<String, dynamic>.from(entry));
      if (summary.id.isEmpty || !seen.add(summary.id)) continue;
      results.add(summary);
    }
    return results;
  }

  Future<MbRelease?> fetchRelease(String id) async {
    if (id.isEmpty) return null;
    final json = await _getJson('/ws/2/release/$id', {
      'inc': 'recordings+artist-credits+genres+tags',
      'fmt': 'json',
    });
    if (json == null) return null;
    final release = MbRelease.fromJson(json);
    return release.id.isEmpty ? null : release;
  }

  void close() {
    _client.close();
  }

  Future<Map<String, dynamic>?> _getJson(
      String path, Map<String, String> params) async {
    final uri = Uri.https('musicbrainz.org', path, params);
    try {
      await _throttle();
      final response = await _client.get(uri, headers: {
        'User-Agent': musicBrainzUserAgent,
        'Accept': 'application/json',
      }).timeout(timeout);
      if (response.statusCode != 200) return null;
      final decoded = json.decode(response.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _throttle() async {
    final last = _lastRequest;
    if (last != null) {
      final elapsed = DateTime.now().difference(last);
      if (elapsed < minInterval) {
        await Future<void>.delayed(minInterval - elapsed);
      }
    }
    _lastRequest = DateTime.now();
  }
}

String _clean(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

/// MusicBrainz credits are a list of names; join them so a featured guest
/// keeps their name in the string instead of being dropped.
String _artistCredits(Object? value) {
  if (value is! List || value.isEmpty) return '';
  final names = <String>[];
  for (final entry in value) {
    if (entry is! Map) continue;
    final name = (entry['name'] ?? '').toString().trim();
    if (name.isNotEmpty && !names.contains(name)) names.add(name);
  }
  return names.join(', ');
}
