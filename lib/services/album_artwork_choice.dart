/// A cover picked from an artwork source has to outlive the code that rewrites
/// an album's `cover`: the library-brain rebuild, the embedded-cover scan and
/// the background album merge each write their own art. The pick is kept in its
/// own field and carried across those rewrites, so the album keeps the chosen
/// image instead of falling back to whatever the tags held.
class AlbumArtworkChoice {
  const AlbumArtworkChoice._();

  static const String coverField = 'customCoverUrl';

  /// The cover the user picked, if any.
  static String chosen(Map<String, String> album) =>
      (album[coverField] ?? '').trim();

  /// The pick a rebuilt entry should keep: the album's own, else the one the
  /// entry already remembered.
  static String carry(
    Map<String, String> album,
    Map<String, String> previous,
  ) {
    final pick = chosen(album);
    if (pick.isNotEmpty) return pick;
    return (previous[coverField] ?? '').trim();
  }

  /// A scan may only fill in art when no cover has been chosen.
  static bool blocksScan(Map<String, String> album) => chosen(album).isNotEmpty;
}
