import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:musix/main.dart';
import 'package:musix/services/playback_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _localPath = '/storage/emulated/0/Music/x.flac';

drive.File _driveTrack(String id) => drive.File(
      id: id,
      name: '$id.mp3',
      mimeType: 'audio/mpeg',
      size: '1024',
      modifiedTime: DateTime.parse('2024-05-01T10:00:00.000Z'),
      thumbnailLink: 'https://example.test/$id.jpg',
    );

drive.File _localTrack() => drive.File()
  ..id = DriveUtils.localIdForPath(_localPath)
  ..name = 'x.flac'
  ..mimeType = 'audio/flac'
  ..appProperties = <String, String>{'path': _localPath, 'source': 'local'};

PlaybackCheckpoint? _roundTrip(PlaybackCheckpoint checkpoint) =>
    PlaybackCheckpoint.fromJson(
        Map<String, dynamic>.from(checkpoint.toJson()));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('keeps the queue order, the current track and the position', () {
    final restored = _roundTrip(PlaybackCheckpoint(
      queue: [_driveTrack('a'), _driveTrack('b'), _driveTrack('c')],
      index: 1,
      positionMs: 42000,
      shuffle: true,
      repeatOne: true,
      coverUrl: 'https://example.test/cover.jpg',
    ));

    expect(restored, isNotNull);
    expect(restored!.queue.map((file) => file.id).toList(), ['a', 'b', 'c']);
    expect(restored.track?.id, 'b');
    expect(restored.positionMs, 42000);
    expect(restored.shuffle, isTrue);
    expect(restored.repeatOne, isTrue);
    expect(restored.coverUrl, 'https://example.test/cover.jpg');
    expect(restored.queue.first.size, '1024');
    expect(restored.queue.first.thumbnailLink, 'https://example.test/a.jpg');
    expect(
      restored.queue.first.modifiedTime?.toIso8601String(),
      '2024-05-01T10:00:00.000Z',
    );
  });

  test('a local track is still playable after the round trip', () {
    final restored =
        _roundTrip(PlaybackCheckpoint(queue: [_localTrack()], index: 0, positionMs: 0));

    expect(DriveUtils.isLocalFile(restored!.queue.single), isTrue);
    expect(DriveUtils.localPath(restored.queue.single), _localPath);
  });

  test('survives a real save and load', () async {
    await PlaybackCheckpoint(
      queue: [_driveTrack('a'), _driveTrack('b')],
      index: 1,
      positionMs: 9000,
    ).save();

    final loaded = await PlaybackCheckpoint.load();

    expect(loaded, isNotNull);
    expect(loaded!.queue.length, 2);
    expect(loaded.track?.id, 'b');
    expect(loaded.positionMs, 9000);

    await PlaybackCheckpoint.clear();
    expect(await PlaybackCheckpoint.load(), isNull);
  });

  test('a stale index and a negative position are clamped', () {
    final json = PlaybackCheckpoint(
      queue: [_driveTrack('a'), _driveTrack('b')],
      index: 0,
      positionMs: 0,
    ).toJson();
    json['index'] = 9;
    json['positionMs'] = -5;

    final restored = PlaybackCheckpoint.fromJson(json);

    expect(restored!.index, 0);
    expect(restored.positionMs, 0);
    expect(restored.track?.id, 'a');
  });

  test('an empty or malformed queue restores nothing', () {
    expect(PlaybackCheckpoint.fromJson(<String, dynamic>{'queue': <Object>[]}),
        isNull);
    expect(PlaybackCheckpoint.fromJson(<String, dynamic>{'queue': 'nope'}), isNull);
    expect(PlaybackCheckpoint.fromJson(<String, dynamic>{}), isNull);
  });
}
