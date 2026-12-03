/// One parser for album folder names, shared by the app and the background
/// metadata scanner.
///
/// Folders here are mostly "Artist - Album", but a handful are the other way
/// round. Deciding the order by a global majority vote meant every album of the
/// minority convention had its halves swapped until it was opened, and the two
/// copies of this logic (main.dart and metadata_service.dart) disagreed about
/// the default, so the same folder produced different answers in different
/// screens. Tags decide each album on its own now; artist-first is the fallback.
class FolderName {
  final String artist;
  final String album;

  const FolderName(this.artist, this.album);

  static const FolderName empty = FolderName('', '');

  bool get isEmpty => artist.isEmpty || album.isEmpty;
}

/// Folds punctuation, invisible characters and case so two spellings of a name
/// compare equal. Non-Latin letters are kept on purpose: the ASCII-only strip
/// this replaces turned "K.A.A.N." into a second artist and could reduce a
/// Japanese name to nothing.
String folderNameKey(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[\u200b-\u200f\u202a-\u202e\ufeff]'), '')
    .replaceAll('\u00a0', ' ')
    .replaceAll(RegExp(r'''[.,;:!?/\\|()\[\]{}<>"“”‘’`^~#*+=_–—-]+'''), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _cleanFolderPart(String value) {
  final cleaned =
      value.replaceAll('\u0000', '').replaceAll(RegExp(r'\s+'), ' ').trim();
  final lower = cleaned.toLowerCase();
  if (lower == 'unknown' ||
      lower == 'unknown artist' ||
      lower == 'unknown album') {
    return '';
  }
  return cleaned;
}

/// Splits a folder name into its artist and album halves.
///
/// [tagArtist] and [tagTitle] are whatever the album's tags (or its saved
/// metadata) already say; when one of them matches a half, that decides which
/// side is which. Without tags, "Artist - Album" is assumed. Returns
/// [FolderName.empty] when the name has no separator or either half is junk.
FolderName parseFolderName(
  String raw, {
  String tagArtist = '',
  String tagTitle = '',
}) {
  final cleaned = raw
      .replaceAll(RegExp(r'\s*\[(19|20)\d{2}\]\s*'), ' ')
      .replaceAll(RegExp(r'\s*\((19|20)\d{2}\)\s*'), ' ')
      .trim();

  final parts = cleaned.split(RegExp(r'\s+[–—-]\s+'));
  if (parts.length < 2) return FolderName.empty;

  final first = _cleanFolderPart(parts.first);
  final second = _cleanFolderPart(parts.sublist(1).join(' - '));
  if (first.isEmpty || second.isEmpty) return FolderName.empty;

  final firstKey = folderNameKey(first);
  final secondKey = folderNameKey(second);
  var artistFirst = true;
  if (firstKey != secondKey) {
    final artistKey = folderNameKey(tagArtist);
    final titleKey = folderNameKey(tagTitle);
    if (artistKey.isNotEmpty &&
        (artistKey == firstKey || artistKey == secondKey)) {
      artistFirst = artistKey == firstKey;
    } else if (titleKey.isNotEmpty &&
        (titleKey == firstKey || titleKey == secondKey)) {
      artistFirst = titleKey == secondKey;
    }
  }

  return artistFirst ? FolderName(first, second) : FolderName(second, first);
}
