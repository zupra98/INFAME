import 'package:flutter_test/flutter_test.dart';
import 'package:musix/services/album_artwork_choice.dart';

void main() {
  /// The album record as the picker leaves it: the embedded art is still there
  /// in `cover`, and the chosen artwork sits beside it in `customCoverUrl`.
  Map<String, String> album() => {
        'id': 'the-low-end-theory',
        'name': 'The Low End Theory',
        'cover': 'file:///embedded/low-end.jpg',
        AlbumArtworkChoice.coverField: 'file:///chosen/discogs-low-end.jpg',
      };

  test('a picked cover survives a library rebuild', () {
    final picked = album();

    // The brain rebuild starts from a fixed field list, so its first draft has
    // no customCoverUrl and still points at tag art.
    final rebuilt = <String, String>{
      'albumId': 'the-low-end-theory',
      'cover': 'file:///embedded/low-end.jpg',
    };

    final carried = AlbumArtworkChoice.carry(picked, rebuilt);
    expect(carried, 'file:///chosen/discogs-low-end.jpg');

    rebuilt['cover'] = carried;
    rebuilt[AlbumArtworkChoice.coverField] = carried;

    // A second rebuild now starts from the brain entry rather than the album.
    final secondPass = <String, String>{
      'cover': 'file:///embedded/low-end.jpg',
    };
    expect(
      AlbumArtworkChoice.carry(secondPass, rebuilt),
      'file:///chosen/discogs-low-end.jpg',
    );
  });

  test('a metadata scan may not replace a picked cover', () {
    expect(AlbumArtworkChoice.blocksScan(album()), isTrue);

    final neverPicked = <String, String>{
      'id': 'the-low-end-theory',
      'cover': '',
    };
    expect(AlbumArtworkChoice.blocksScan(neverPicked), isFalse);
  });

  test('the pick is read from its own field, not from tag art', () {
    final picked = album();
    expect(AlbumArtworkChoice.chosen(picked), 'file:///chosen/discogs-low-end.jpg');

    picked['cover'] = 'file:///embedded/replacement.jpg';
    expect(AlbumArtworkChoice.chosen(picked), 'file:///chosen/discogs-low-end.jpg');
  });
}
