import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:musix/models/track_metadata.dart';

drive.File _file({String? modifiedTime, String? size}) => drive.File(
      id: 'file-1',
      name: 'song.flac',
      size: size,
      modifiedTime:
          modifiedTime == null ? null : DateTime.parse(modifiedTime),
    );

void main() {
  group('TrackMetadata.matchesFile', () {
    const recorded = TrackMetadata(
      title: 'Title',
      artist: 'Artist',
      modifiedTime: '2024-05-01T10:00:00.000Z',
      size: '1234',
    );

    test('accepts an unchanged file', () {
      expect(
        recorded.matchesFile(
          _file(modifiedTime: '2024-05-01T10:00:00.000Z', size: '1234'),
        ),
        isTrue,
      );
    });

    test('rejects a file whose modifiedTime moved', () {
      expect(
        recorded.matchesFile(
          _file(modifiedTime: '2024-06-02T10:00:00.000Z', size: '1234'),
        ),
        isFalse,
      );
    });

    test('rejects a file whose size changed', () {
      expect(
        recorded.matchesFile(
          _file(modifiedTime: '2024-05-01T10:00:00.000Z', size: '99'),
        ),
        isFalse,
      );
    });

    test('accepts when nothing was recorded to compare against', () {
      const guess = TrackMetadata(title: 'Title', artist: 'Artist');
      expect(
        guess.matchesFile(
          _file(modifiedTime: '2024-05-01T10:00:00.000Z', size: '42'),
        ),
        isTrue,
      );
    });
  });
}
