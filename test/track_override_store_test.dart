import 'package:flutter_test/flutter_test.dart';
import 'package:musix/services/track_override_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TrackOverrideStore.clear();
  });

  test('chosen values win over the tags, other fields survive', () async {
    await TrackOverrideStore.putAll({
      'track-1': {'title': 'Bara för att', 'artist': 'Ayo'},
    });

    final merged = TrackOverrideStore.merge('track-1', {
      'title': '02 Bara for att',
      'artist': 'Unknown Artist',
      'durationMs': '214000',
    });

    expect(merged['title'], 'Bara för att');
    expect(merged['artist'], 'Ayo');
    expect(merged['durationMs'], '214000');
  });

  test('a track without a choice keeps its tags', () async {
    final base = {'title': 'x', 'artist': 'Unknown Artist'};
    expect(TrackOverrideStore.merge('other', base), base);
  });

  test('the choice is stored once per track and clearing removes it', () async {
    await TrackOverrideStore.putAll({
      'track-1': {'artist': 'Ayo'},
      'track-1 ': {'artist': 'Ayo'},
    });
    expect(TrackOverrideStore.count, 1);

    await TrackOverrideStore.clear();
    expect(TrackOverrideStore.count, 0);
    expect(TrackOverrideStore.forTrack('track-1'), isNull);
  });
}
