import 'package:flutter_test/flutter_test.dart';
import 'package:musix/widgets/cover_picker_sheet.dart';

CoverPick pick(String url, {String source = 'Cover Art Archive'}) => CoverPick(
      source: source,
      title: 'OK Computer',
      artist: 'Radiohead',
      year: '1997',
      imageUrl: url,
      thumbnailUrl: url,
    );

void main() {
  group('dedupeCoverPicks', () {
    test('drops the same image from several sources, keeping the first', () {
      final picks = dedupeCoverPicks([
        pick('https://a/1.jpg', source: 'iTunes'),
        pick('https://a/1.jpg', source: 'Cover Art Archive'),
        pick('https://a/2.jpg'),
      ]);
      expect(picks.map((p) => p.imageUrl).toList(),
          ['https://a/1.jpg', 'https://a/2.jpg']);
      expect(picks.first.source, 'iTunes');
    });

    test('ignores candidates without an image', () {
      expect(dedupeCoverPicks([pick('  '), pick('https://a/1.jpg')]).length, 1);
    });
  });

  test('label joins only the parts that are present', () {
    expect(pick('https://a/1.jpg').label, 'Radiohead • OK Computer • 1997');
    const bare = CoverPick(
      source: 'iTunes',
      title: 'Untitled',
      artist: '',
      year: '',
      imageUrl: 'https://a/1.jpg',
      thumbnailUrl: 'https://a/1.jpg',
    );
    expect(bare.label, 'Untitled');
  });
}
