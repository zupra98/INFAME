import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musix/services/discogs_client.dart';

void main() {
  test('search sends the token and splits "Artist - Album"', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'results': [
            {
              'id': 1,
              'title': 'Radiohead - OK Computer',
              'year': 1997,
              'thumb': 'https://t/1.jpg',
              'cover_image': 'https://c/1.jpg',
              'label': ['Parlophone'],
              'format': ['CD'],
            },
          ],
        }),
        200,
      );
    });

    final discogs = DiscogsClient(
        token: 'secret', client: client, minInterval: Duration.zero);
    final results =
        await discogs.searchReleases(album: 'OK Computer', artist: 'Radiohead');

    expect(requests.single.headers['Authorization'], 'Discogs token=secret');
    expect(requests.single.headers['User-Agent'], discogsUserAgent);
    expect(requests.single.url.queryParameters['release_title'], 'OK Computer');
    expect(requests.single.url.queryParameters['artist'], 'Radiohead');
    expect(results.single.title, 'OK Computer');
    expect(results.single.artist, 'Radiohead');
    expect(results.single.year, '1997');
    expect(results.single.label, 'Parlophone');
    expect(results.single.coverUrl, 'https://c/1.jpg');
  });

  test('without a token nothing is requested', () async {
    var called = false;
    final client = MockClient((request) async {
      called = true;
      return http.Response('{}', 200);
    });
    final discogs = DiscogsClient(
        token: '   ', client: client, minInterval: Duration.zero);

    expect(await discogs.searchReleases(album: 'Illmatic'), isEmpty);
    expect(await discogs.fetchRelease(1), isNull);
    expect(called, isFalse);
  });

  test('a rejected token is an empty result, not a crash', () async {
    final client = MockClient(
        (request) async => http.Response('{"message":"unauthorized"}', 401));
    final discogs = DiscogsClient(
        token: 'bad', client: client, minInterval: Duration.zero);

    expect(await discogs.searchReleases(album: 'Illmatic'), isEmpty);
    expect(await discogs.fetchRelease(5), isNull);
  });

  test('release detail prefers the primary image and keeps the tracklist',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/releases/42');
      return http.Response(
        jsonEncode({
          'id': 42,
          'title': 'Illmatic',
          'year': 1994,
          'artists': [
            {'name': 'Nas'}
          ],
          'labels': [
            {'name': 'Columbia'}
          ],
          'genres': ['Hip Hop'],
          'images': [
            {
              'type': 'secondary',
              'uri': 'https://c/back.jpg',
              'uri150': 'https://t/back.jpg',
            },
            {
              'type': 'primary',
              'uri': 'https://c/front.jpg',
              'uri150': 'https://t/front.jpg',
            },
          ],
          'tracklist': [
            {'position': '1', 'title': 'The Genesis', 'duration': '3:45'},
            {'position': '2', 'title': 'N.Y. State of Mind', 'duration': '4:54'},
          ],
        }),
        200,
      );
    });

    final discogs = DiscogsClient(
        token: 'ok', client: client, minInterval: Duration.zero);
    final release = await discogs.fetchRelease(42);

    expect(release!.title, 'Illmatic');
    expect(release.artist, 'Nas');
    expect(release.label, 'Columbia');
    expect(release.year, '1994');
    expect(release.genres, ['Hip Hop']);
    expect(release.imageUrl, 'https://c/front.jpg');
    expect(release.thumbnailUrl, 'https://t/front.jpg');
    expect(release.tracklist.map((t) => t.title).toList(),
        ['The Genesis', 'N.Y. State of Mind']);
  });
  test('strips the Discogs disambiguation number from artist names', () {
    expect(cleanDiscogsArtist('Ayo (3)'), 'Ayo');
    expect(cleanDiscogsArtist('Ayo'), 'Ayo');
    expect(cleanDiscogsArtist('The Fall (2)'), 'The Fall');
    expect(cleanDiscogsArtist('  Ayo (12)  '), 'Ayo');
  });
}
