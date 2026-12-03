import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musix/services/musicbrainz_client.dart';

void main() {
  test('search sends a user agent and reads the release list', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'releases': [
            {
              'id': 'mbid-1',
              'title': 'Del 2: Uppföljaren',
              'date': '2001-09-10',
              'track-count': 14,
              'artist-credit': [
                {'name': 'Ayo'}
              ],
              'label-info': [
                {
                  'label': {'name': 'Universal'}
                }
              ],
              'cover-art-archive': {'front': true},
            },
          ],
        }),
        200,
      );
    });

    final mb = MusicBrainzClient(client: client, minInterval: Duration.zero);
    final results =
        await mb.searchReleases(album: 'Del 2: Uppföljaren', artist: 'Ayo');

    expect(requests.single.headers['User-Agent'], musicBrainzUserAgent);
    expect(requests.single.url.queryParameters['query'],
        'release:"Del 2: Uppföljaren" AND artist:"Ayo"');
    expect(results.single.title, 'Del 2: Uppföljaren');
    expect(results.single.artist, 'Ayo');
    expect(results.single.year, '2001');
    expect(results.single.label, 'Universal');
    expect(results.single.trackCount, 14);
    expect(results.single.hasCover, isTrue);
  });

  test('release detail keeps track credits and genre', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/ws/2/release/mbid-1');
      return http.Response(
        jsonEncode({
          'id': 'mbid-1',
          'title': 'Del 2: Uppföljaren',
          'date': '2001',
          'artist-credit': [
            {'name': 'Ayo'}
          ],
          'genres': [
            {'name': 'Pop'}
          ],
          'media': [
            {
              'tracks': [
                {
                  'number': '1',
                  'title': 'Bara för att',
                  'length': 214000,
                  'artist-credit': [
                    {'name': 'Ayo'},
                    {'name': 'Feldman'}
                  ],
                },
                {
                  'number': '2',
                  'title': 'En helt ny dag',
                  'length': 198000,
                  'artist-credit': [
                    {'name': 'Ayo'}
                  ],
                },
              ],
            },
          ],
        }),
        200,
      );
    });

    final mb = MusicBrainzClient(client: client, minInterval: Duration.zero);
    final release = await mb.fetchRelease('mbid-1');

    expect(release!.artist, 'Ayo');
    expect(release.year, '2001');
    expect(release.genre, 'Pop');
    expect(release.tracks.map((t) => t.title).toList(),
        ['Bara för att', 'En helt ny dag']);
    expect(release.tracks.first.artist, 'Ayo, Feldman');
    expect(release.tracks.first.durationMs, 214000);
  });

  test('cover art urls point at the archive', () {
    expect(coverArtArchiveUrl('abc'), 'https://coverartarchive.org/release/abc/front-500');
    expect(coverArtArchiveUrl('abc', thumbnail: true),
        'https://coverartarchive.org/release/abc/front-250');
  });
}
