import 'package:flutter_test/flutter_test.dart';
import 'package:musix/utils/folder_name_parser.dart';

void main() {
  group('parseFolderName', () {
    test('assumes artist-first when no tag hints at the order', () {
      final parsed = parseFolderName('Slim Thug - Already Platinum');
      expect(parsed.artist, 'Slim Thug');
      expect(parsed.album, 'Already Platinum');
    });

    test('an artist tag flips an album-first folder', () {
      final parsed = parseFolderName(
        'Already Platinum - Slim Thug',
        tagArtist: 'Slim Thug',
      );
      expect(parsed.artist, 'Slim Thug');
      expect(parsed.album, 'Already Platinum');
    });

    test('an album tag decides the order too', () {
      final parsed = parseFolderName(
        'Already Platinum - Slim Thug',
        tagTitle: 'Already Platinum',
      );
      expect(parsed.artist, 'Slim Thug');
      expect(parsed.album, 'Already Platinum');
    });

    test('ignores a year suffix when splitting', () {
      final parsed = parseFolderName(
          'A Tribe Called Quest - Midnight Marauders [1993]');
      expect(parsed.artist, 'A Tribe Called Quest');
      expect(parsed.album, 'Midnight Marauders');
    });

    test('a name without a separator has no halves', () {
      expect(parseFolderName('Temps mort (Réédition)').isEmpty, isTrue);
    });

    test('a self-titled folder stays artist-first', () {
      final parsed = parseFolderName('Aaliyah - Aaliyah');
      expect(parsed.artist, 'Aaliyah');
      expect(parsed.album, 'Aaliyah');
    });
  });

  group('folderNameKey', () {
    test('folds punctuation but keeps non-Latin letters', () {
      expect(folderNameKey('K.A.A.N.'), 'k a a n');
      expect(folderNameKey('坂本龍一'), '坂本龍一');
    });
  });
}
