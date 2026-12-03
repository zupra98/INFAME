import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:musix/main.dart';
import 'package:musix/services/drive_crawler.dart';

drive.File _track(String id, {String size = '100'}) => drive.File(
      id: id,
      name: '$id.mp3',
      mimeType: 'audio/mpeg',
      size: size,
    );

drive.File _mp3File(String id, int size) => drive.File(
      id: id,
      name: '$id.mp3',
      mimeType: 'audio/mpeg',
      size: '$size',
    );

/// Answers `alt=media` requests out of [payload] the way Drive does, and keeps
/// every Range header it was asked for so a test can count the round trips.
class _FakeDriveMedia {
  _FakeDriveMedia(this.payload);

  final Uint8List payload;
  final List<String> ranges = <String>[];

  http.Client get client => MockClient((request) async {
        final range = request.headers['Range'] ?? request.headers['range'] ?? '';
        ranges.add(range);

        final match = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range);
        if (match == null) return http.Response.bytes(payload, 200);

        final start = int.parse(match.group(1)!);
        final end = int.parse(match.group(2)!) + 1;
        if (start >= payload.length) {
          return http.Response.bytes(const <int>[], 206);
        }
        final slice =
            payload.sublist(start, end > payload.length ? payload.length : end);
        return http.Response.bytes(slice, 206);
      });
}

Uint8List _be32(int value) => Uint8List.fromList(
    [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]);

Uint8List _frame(String id, List<int> payload) {
  final b = BytesBuilder();
  b.add(ascii.encode(id));
  b.add(_be32(payload.length));
  b.add(<int>[0, 0]);
  b.add(payload);
  return b.toBytes();
}

Uint8List _textFrame(String id, String text) =>
    _frame(id, <int>[0x00, ...latin1.encode(text)]);

/// APIC: encoding, mime, 0, picture type, description, 0, image bytes.
Uint8List _apicFrame(List<int> image) => _frame('APIC', <int>[
      0x00,
      ...latin1.encode('image/jpeg'),
      0x00,
      0x03,
      ...latin1.encode('Cover'),
      0x00,
      ...image,
    ]);

Uint8List _id3v23(List<Uint8List> frames) {
  final body = BytesBuilder();
  for (final frame in frames) {
    body.add(frame);
  }
  final payload = body.toBytes();
  final size = payload.length;
  final b = BytesBuilder();
  b.add(ascii.encode('ID3'));
  b.add(<int>[3, 0, 0]);
  b.add(<int>[
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
  ]);
  b.add(payload);
  return b.toBytes();
}

void main() {
  group('covers are captured during the text pass', () {
    final albumA = <String, String>{'id': 'album-a', 'name': 'Album A'};
    final albumB = <String, String>{'id': 'album-b', 'name': 'Album B'};

    test('asks the smallest file of each album to return its art', () {
      final tracks = <String, List<drive.File>>{
        'album-a': [_track('a-big', size: '900'), _track('a-small', size: '100')],
        'album-b': [_track('b-only', size: '300')],
      };

      final probes = selectCoverProbeTracks(
        albums: [albumA, albumB],
        tracksOf: (album) => tracks[album['id']]!,
        isTagCached: (_) => false,
      );

      expect(probes.keys, unorderedEquals(<String>['a-small', 'b-only']));
      expect(probes['a-small'], same(albumA));
      expect(probes['b-only'], same(albumB));
    });

    test('never asks one album for more than one probe', () {
      final probes = selectCoverProbeTracks(
        albums: [albumA],
        tracksOf: (_) => [_track('t1', size: '100'), _track('t2', size: '200')],
        isTagCached: (_) => false,
      );

      expect(probes.keys.single, 't1');
    });

    test('falls through to the next file when the smallest tags are cached',
        () {
      final probes = selectCoverProbeTracks(
        albums: [albumA],
        tracksOf: (_) => [
          _track('cached-small', size: '100'),
          _track('cached-mid', size: '200'),
          _track('fresh', size: '300'),
        ],
        isTagCached: (track) => track.id != 'fresh',
      );

      expect(probes.keys.single, 'fresh');
    });

    test('returns nothing when every candidate is already cached', () {
      final probes = selectCoverProbeTracks(
        albums: [albumA],
        tracksOf: (_) => [_track('t1'), _track('t2')],
        isTagCached: (_) => true,
      );

      expect(probes, isEmpty);
    });

    test('returns nothing for an album with no tracks', () {
      final probes = selectCoverProbeTracks(
        albums: [albumA],
        tracksOf: (_) => const <drive.File>[],
        isTagCached: (_) => false,
      );

      expect(probes, isEmpty);
    });

    test('one head read returns the tags and the embedded art together',
        () async {
      final art =
          Uint8List.fromList(List<int>.generate(64, (i) => 0xC0 + (i % 16)));
      final media = _FakeDriveMedia(_id3v23([
        _textFrame('TIT2', 'Ta det lugnt'),
        _textFrame('TPE1', 'Dungen'),
        _textFrame('TALB', 'Ta det lugnt'),
        _apicFrame(art),
      ]));

      final result = await FastTagReader.read(
        file: _mp3File('one-read', media.payload.length),
        token: 'token',
        client: media.client,
      );

      expect(result, isNotNull);
      expect(result!.title, 'Ta det lugnt');
      expect(result.artist, 'Dungen');
      expect(result.album, 'Ta det lugnt');
      expect(result.coverBytes, equals(art));
      expect(media.ranges, <String>['bytes=0-8191'],
          reason: 'tag and art must arrive in the single head read');
    });

    test('art larger than the head probe still comes back in one capture',
        () async {
      final art =
          Uint8List.fromList(List<int>.generate(20 * 1024, (i) => i % 256));
      final media = _FakeDriveMedia(_id3v23([
        _textFrame('TIT2', 'Illmatic'),
        _apicFrame(art),
      ]));

      final result = await FastTagReader.read(
        file: _mp3File('big-art', media.payload.length),
        token: 'token',
        client: media.client,
      );

      expect(result, isNotNull);
      expect(result!.title, 'Illmatic');
      expect(result.coverBytes, equals(art));
      expect(media.ranges.length, 2,
          reason: 'a tag past 8 KB takes the follow-up range read');
      expect(media.ranges.first, 'bytes=0-8191');
    });

    test('readCover false keeps the tags and skips the art', () async {
      final art = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
      final media = _FakeDriveMedia(_id3v23([
        _textFrame('TIT2', 'Stillmatic'),
        _textFrame('TPE1', 'Nas'),
        _apicFrame(art),
      ]));

      final result = await FastTagReader.read(
        file: _mp3File('text-only', media.payload.length),
        token: 'token',
        readCover: false,
        client: media.client,
      );

      expect(result, isNotNull);
      expect(result!.title, 'Stillmatic');
      expect(result.artist, 'Nas');
      expect(result.coverBytes, isNull);
    });

    test('a file that does not start with an ID3 header is rejected', () async {
      final media = _FakeDriveMedia(Uint8List.fromList(
          List<int>.generate(64, (i) => 0x41 + (i % 8))));

      final result = await FastTagReader.read(
        file: _mp3File('not-id3', media.payload.length),
        token: 'token',
        client: media.client,
      );

      expect(result, isNull);
    });
  });

  group('parallel crawl fan-out', () {
    // root
    //  ├─ disc-a → side-a1, side-a2
    //  └─ disc-b → side-b1
    final tree = <String, List<List<String>>>{
      'root': [
        ['disc-a', 'Disc A'],
        ['disc-b', 'Disc B'],
      ],
      'disc-a': [
        ['side-a1', 'Side A1'],
        ['side-a2', 'Side A2'],
      ],
      'disc-b': [
        ['side-b1', 'Side B1'],
      ],
      'side-a1': const <List<String>>[],
      'side-a2': const <List<String>>[],
      'side-b1': const <List<String>>[],
    };

    test('visits every folder in the tree exactly once', () async {
      final visited = <String>[];

      final foldersVisited = await crawlFolderTree(
        (id, name, parentId) async {
          visited.add(id);
          return tree[id] ?? const <List<String>>[];
        },
        roots: [
          ['root', 'Root']
        ],
        workers: 6,
      );

      expect(visited.toSet(), tree.keys.toSet());
      expect(visited.length, tree.length);
      expect(foldersVisited, tree.length);
    });

    test('keeps several folders in flight without exceeding the worker cap',
        () async {
      var inFlight = 0;
      var maxSeen = 0;

      final foldersVisited = await crawlFolderTree(
        (id, name, parentId) async {
          inFlight++;
          if (inFlight > maxSeen) maxSeen = inFlight;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          inFlight--;
          if (id != 'root') return const <List<String>>[];
          return <List<String>>[
            for (var i = 0; i < 8; i++) <String>['leaf$i', 'Leaf $i'],
          ];
        },
        roots: [
          ['root', 'Root']
        ],
        workers: 3,
      );

      expect(foldersVisited, 9);
      expect(maxSeen, greaterThan(1), reason: 'crawl must run in parallel');
      expect(maxSeen, lessThanOrEqualTo(3));
    });

    test('a failing folder does not stop its siblings', () async {
      final visited = <String>[];
      final errors = <String>[];

      final foldersVisited = await crawlFolderTree(
        (id, name, parentId) async {
          visited.add(id);
          if (id == 'broken') throw StateError('File not found: 404');
          return id == 'root'
              ? [
                  ['ok-1', 'Ok 1'],
                  ['broken', 'Broken'],
                  ['ok-2', 'Ok 2'],
                ]
              : const <List<String>>[];
        },
        roots: [
          ['root', 'Root']
        ],
        onError: (id, error) => errors.add(id),
      );

      expect(visited, containsAll(<String>['ok-1', 'ok-2']));
      expect(errors, ['broken']);
      expect(foldersVisited, 3);
    });

    test('a folder with no sub folders completes', () async {
      final foldersVisited = await crawlFolderTree(
        (id, name, parentId) async => const <List<String>>[],
        roots: [
          ['only', 'Only']
        ],
      );

      expect(foldersVisited, 1);
    });
  });

  group('album identity', () {
    test('two albums sharing a name stay separate', () {
      expect(
        albumGroupKey('folder-a', 'Greatest Hits', 'root'),
        isNot(albumGroupKey('folder-b', 'Greatest Hits', 'root')),
      );
    });

    test('a disc folder joins the album folder that holds it', () {
      final album = albumGroupKey('album-folder', 'Illmatic', 'root');
      expect(albumGroupKey('disc-2', 'Disc 2', 'album-folder'), album);
    });

    test('disc folders of different albums do not merge', () {
      expect(
        albumGroupKey('cd-a', 'CD 1', 'album-a'),
        isNot(albumGroupKey('cd-b', 'CD 1', 'album-b')),
      );
    });

    test('a folder literally called "Disc 2" no longer strips to nothing', () {
      expect(albumDisplayName('Disc 2'), '');
      expect(
        albumGroupKey('only-disc', 'Disc 2', 'album-x'),
        albumGroupKey('album-x', 'Anything at all', 'root'),
      );
    });

    test('keeps a normal name and drops only the disc suffix', () {
      expect(albumDisplayName('Ta det lugnt'), 'Ta det lugnt');
      expect(albumDisplayName('The Wall (Disc 2)'), 'The Wall');
      expect(albumDisplayName('Madvillainy CD1'), 'Madvillainy');
    });
  });
}
