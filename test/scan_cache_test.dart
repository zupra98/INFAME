import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:musix/main.dart';
import 'package:musix/models/track_metadata.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _stampA = 'folder-a:2024-05-01T10:00:00.000Z';
const _stampB = 'folder-a:2024-06-01T10:00:00.000Z';

drive.File _file(String id, {String size = '100'}) => drive.File(
      id: id,
      name: '$id.flac',
      mimeType: 'audio/flac',
      size: size,
      modifiedTime: DateTime.parse('2024-05-01T10:00:00.000Z'),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('AlbumListingStore', () {
    test('returns the stored listing when the folder stamp still matches',
        () async {
      final store = AlbumListingStore();
      store.store('album-1', _stampA, [_file('t1'), _file('t2')]);
      await store.persistNow();

      final files = store.lookup('album-1', _stampA);

      expect(files, isNotNull);
      expect(files!.map((f) => f.id), ['t1', 't2']);
      expect(files.first.name, 't1.flac');
      expect(files.first.mimeType, 'audio/flac');
      expect(files.first.size, '100');
      expect(
        files.first.modifiedTime?.toIso8601String(),
        '2024-05-01T10:00:00.000Z',
      );
      expect(store.hits, 1);
      expect(store.misses, 1);
    });

    test('misses when the folder stamp moved', () async {
      final store = AlbumListingStore();
      store.store('album-1', _stampA, [_file('t1')]);

      expect(store.lookup('album-1', _stampB), isNull);
      expect(store.hits, 0);
    });

    test('misses for an album that was never listed', () {
      final store = AlbumListingStore();
      expect(store.lookup('album-unknown', _stampA), isNull);
    });

    test('lookupTrusted ignores the stamp entirely', () async {
      final store = AlbumListingStore();
      store.store('album-1', _stampA, [_file('t1')]);

      final files = store.lookupTrusted('album-1');

      expect(files, isNotNull);
      expect(files!.single.id, 't1');
    });

    test('survives a round trip through storage', () async {
      final store = AlbumListingStore();
      store.store('album-1', _stampA, [_file('t1')]);
      await store.persistNow();

      final reloaded = AlbumListingStore();
      await reloaded.load();

      expect(reloaded.count, 1);
      expect(reloaded.lookup('album-1', _stampA), isNotNull);
    });

    test('clear drops entries and counters', () async {
      final store = AlbumListingStore();
      store.store('album-1', _stampA, [_file('t1')]);
      await store.persistNow();
      store.lookup('album-1', _stampA);

      await store.clear();

      expect(store.count, 0);
      expect(store.lookup('album-1', _stampA), isNull);
      expect(store.hits, 0);
      expect(store.misses, 0);

      final reloaded = AlbumListingStore();
      await reloaded.load();
      expect(reloaded.count, 0);
    });
  });

  group('TrackMetadataStore.forgetIds', () {
    test('drops the cached tags of a changed file only', () async {
      final store = TrackMetadataStore();
      final changed = _file('t1');
      final untouched = _file('t2');

      store.putMemory(changed, const TrackMetadata(title: 'Old', artist: 'A'));
      store.putMemory(untouched, const TrackMetadata(title: 'Kept', artist: 'A'));

      store.forgetIds(['t1']);

      expect(store.peek(changed), isNull);
      expect(store.peek(untouched), isNotNull);
    });

    test('tolerates ids that were never cached', () {
      final store = TrackMetadataStore();
      expect(() => store.forgetIds(['missing', 'also-missing']), returnsNormally);
    });
  });

  group('resuming a paused scan', () {
    TrackMetadata tagged(String title) => TrackMetadata(
          title: title,
          artist: 'A',
          modifiedTime: '2024-05-01T10:00:00.000Z',
          size: '100',
        );

    test('work a paused run checkpointed is skipped by the next run',
        () async {
      final scanned = _file('t1');

      final pausedRun = TrackMetadataStore();
      await pausedRun.put(scanned, tagged('Scanned'));
      await pausedRun.persistNow();

      // A resume starts from an empty store loaded from disk, which is what a
      // restart after a pause looks like.
      final resumedRun = TrackMetadataStore();
      await resumedRun.load();

      expect(resumedRun.peekFresh(scanned), isNotNull);
      expect(resumedRun.peekFresh(_file('t1', size: '200')), isNull,
          reason: 'a file edited meanwhile still has to be read again');
    });

    test('a resumed run does not re-read tracks it never reached', () async {
      final pausedRun = TrackMetadataStore();
      await pausedRun.put(_file('done'), tagged('Done'));
      await pausedRun.persistNow();

      final resumedRun = TrackMetadataStore();
      await resumedRun.load();

      expect(resumedRun.peekFresh(_file('never-reached')), isNull);
    });
  });
}
