import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String discogsTokenPrefsKey = 'musix_discogs_token_v1';

/// Discogs requires a unique, honest User-Agent or it answers with nothing.
const String discogsUserAgent = 'INFAME/1.0 +https://github.com/infame-musix';

Future<String> loadDiscogsToken() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(discogsTokenPrefsKey) ?? '').trim();
  } catch (_) {
    return '';
  }
}

Future<void> saveDiscogsToken(String token) async {
  final prefs = await SharedPreferences.getInstance();
  final clean = token.trim();
  if (clean.isEmpty) {
    await prefs.remove(discogsTokenPrefsKey);
  } else {
    await prefs.setString(discogsTokenPrefsKey, clean);
  }
}

/// Discogs disambiguates duplicate artist names with a trailing number:
/// "Ayo (3)" is the artist Ayo. That suffix is a database id, not part of
/// the name, so it is stripped before anything is shown or saved.
String cleanDiscogsArtist(String value) =>
    value.replaceAll(RegExp(r'\s*\(\d+\)\s*$'), '').trim();

/// One row of a Discogs release search.
class DiscogsReleaseSummary {
  final int id;
  final String title;
  final String artist;
  final String year;
  final String label;
  final String format;
  final String country;
  final String thumbnailUrl;
  final String coverUrl;

  const DiscogsReleaseSummary({
    required this.id,
    required this.title,
    required this.artist,
    required this.year,
    required this.label,
    required this.format,
    required this.country,
    required this.thumbnailUrl,
    required this.coverUrl,
  });

  /// Discogs search titles read "Artist - Album"; the artist is also often
  /// already stripped into the title, so split it back out when present.
  factory DiscogsReleaseSummary.fromJson(Map<String, dynamic> json) {
    final id = _asInt(json['id']) ?? _asInt(json['release_id']) ?? 0;
    final rawTitle = (json['title'] ?? '').toString().trim();
    var artist = _firstString(json['artist']);
    var title = rawTitle;

    final dash = rawTitle.indexOf(' - ');
    if (dash > 0) {
      artist = artist.isEmpty ? rawTitle.substring(0, dash).trim() : artist;
      final rest = rawTitle.substring(dash + 3).trim();
      if (rest.isNotEmpty) title = rest;
    }
    artist = cleanDiscogsArtist(artist);

    return DiscogsReleaseSummary(
      id: id,
      title: title,
      artist: artist,
      year: (json['year'] ?? '').toString().trim(),
      label: _firstString(json['label']),
      format: _firstString(json['format']),
      country: (json['country'] ?? '').toString().trim(),
      thumbnailUrl: (json['thumb'] ?? '').toString().trim(),
      coverUrl: (json['cover_image'] ?? '').toString().trim(),
    );
  }
}

class DiscogsTrack {
  final String position;
  final String title;
  final String duration;

  const DiscogsTrack({
    required this.position,
    required this.title,
    required this.duration,
  });

  factory DiscogsTrack.fromJson(Map<String, dynamic> json) => DiscogsTrack(
        position: (json['position'] ?? '').toString().trim(),
        title: (json['title'] ?? '').toString().trim(),
        duration: (json['duration'] ?? '').toString().trim(),
      );
}

/// A full Discogs release, used to name an album and to fetch its artwork.
class DiscogsRelease {
  final int id;
  final String title;
  final String artist;
  final String year;
  final String label;
  final List<String> genres;
  final List<DiscogsTrack> tracklist;
  final String imageUrl;
  final String thumbnailUrl;

  const DiscogsRelease({
    required this.id,
    required this.title,
    required this.artist,
    required this.year,
    required this.label,
    required this.genres,
    required this.tracklist,
    required this.imageUrl,
    required this.thumbnailUrl,
  });

  factory DiscogsRelease.fromJson(Map<String, dynamic> json) {
    final artists = json['artists'];
    final artist = artists is List
        ? artists
            .whereType<Map>()
            .map((entry) =>
                cleanDiscogsArtist((entry['name'] ?? '').toString()))
            .where((name) => name.isNotEmpty)
            .join(', ')
        : '';

    final labels = json['labels'];
    final label = labels is List && labels.isNotEmpty
        ? (labels.first is Map
            ? ((labels.first as Map)['name'] ?? '').toString().trim()
            : '')
        : '';

    final genres = <String>[];
    for (final key in const ['genres', 'styles']) {
      final list = json[key];
      if (list is List) {
        for (final entry in list) {
          final value = (entry ?? '').toString().trim();
          if (value.isNotEmpty && !genres.contains(value)) genres.add(value);
        }
      }
    }

    final tracks = <DiscogsTrack>[];
    final tracklist = json['tracklist'];
    if (tracklist is List) {
      for (final entry in tracklist) {
        if (entry is! Map) continue;
        final track = DiscogsTrack.fromJson(Map<String, dynamic>.from(entry));
        if (track.title.isNotEmpty) tracks.add(track);
      }
    }

    String image = '';
    String thumb = '';
    final images = json['images'];
    if (images is List) {
      final maps = images.whereType<Map>().toList();
      Map? primary;
      for (final image in maps) {
        if ((image['type'] ?? '').toString() == 'primary') {
          primary = image;
          break;
        }
      }
      final chosen = primary ?? (maps.isNotEmpty ? maps.first : null);
      if (chosen != null) {
        image = (chosen['uri'] ?? '').toString().trim();
        thumb = (chosen['uri150'] ?? '').toString().trim();
      }
    }

    return DiscogsRelease(
      id: _asInt(json['id']) ?? 0,
      title: (json['title'] ?? '').toString().trim(),
      artist: artist,
      year: (json['year'] ?? '').toString().trim(),
      label: label,
      genres: genres,
      tracklist: tracks,
      imageUrl: image,
      thumbnailUrl: thumb.isEmpty ? image : thumb,
    );
  }
}

/// Minimal Discogs v2 client: release search and release detail.
///
/// Discogs answers unauthenticated requests without any image URLs and at
/// 25 requests a minute, so every call here carries a personal token and
/// waits [minInterval] between requests to stay inside the 60/min budget.
class DiscogsClient {
  DiscogsClient({
    required this.token,
    http.Client? client,
    this.minInterval = const Duration(milliseconds: 1100),
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  final String token;
  final Duration minInterval;
  final Duration timeout;
  final http.Client _client;

  DateTime? _lastRequest;

  bool get hasToken => token.trim().isNotEmpty;

  Future<List<DiscogsReleaseSummary>> searchReleases({
    required String album,
    String artist = '',
    int limit = 12,
  }) async {
    final cleanAlbum = _cleanTerm(album);
    final cleanArtist = _cleanTerm(artist);
    if (!hasToken || cleanAlbum.isEmpty) return const <DiscogsReleaseSummary>[];

    final json = await _getJson('/database/search', {
      'type': 'release',
      'release_title': cleanAlbum,
      if (cleanArtist.isNotEmpty &&
          cleanArtist.toLowerCase() != 'unknown artist')
        'artist': cleanArtist,
      'per_page': '$limit',
    });
    if (json == null) return const <DiscogsReleaseSummary>[];

    final results = json['results'];
    if (results is! List) return const <DiscogsReleaseSummary>[];

    final seen = <int>{};
    final releases = <DiscogsReleaseSummary>[];
    for (final entry in results) {
      if (entry is! Map) continue;
      final summary = DiscogsReleaseSummary.fromJson(
          Map<String, dynamic>.from(entry));
      if (summary.id <= 0 || !seen.add(summary.id)) continue;
      releases.add(summary);
    }
    return releases;
  }

  Future<DiscogsRelease?> fetchRelease(int id) async {
    if (!hasToken || id <= 0) return null;
    final json = await _getJson('/releases/$id', const {});
    if (json == null) return null;
    final release = DiscogsRelease.fromJson(json);
    return release.id <= 0 ? null : release;
  }

  void close() {
    _client.close();
  }

  Future<Map<String, dynamic>?> _getJson(
      String path, Map<String, String> params) async {
    final uri = Uri.https('api.discogs.com', path, params);
    try {
      await _throttle();
      final response = await _client.get(uri, headers: {
        'User-Agent': discogsUserAgent,
        'Authorization': 'Discogs token=${token.trim()}',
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

String _cleanTerm(String value) =>
    value.replaceAll(RegExp(r'\s+'), ' ').trim();

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String _firstString(Object? value) {
  if (value is String) return value.trim();
  if (value is List && value.isNotEmpty) return (value.first ?? '').toString().trim();
  if (value is Map) return (value['name'] ?? '').toString().trim();
  return '';
}
