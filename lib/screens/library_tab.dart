part of '../main.dart';

extension BuildLibraryTabExtension on _MainScreenState {
  String _libraryAlbumTitle(Map<String, String> album) {
    return _resolvedAlbumTitle(album);
  }

  String _libraryAlbumArtist(Map<String, String> album) {
    return _resolvedAlbumArtist(album);
  }

  String _libraryAlbumSearchCacheKey(Map<String, String> album) {
    final id = album['id'] ?? '';
    if (id.isNotEmpty) return id;

    final title = album['name'] ?? album['displayName'] ?? '';
    final artist = album['artist'] ?? '';

    return '$title|$artist';
  }

  String _cachedLibraryAlbumSearchText(Map<String, String> album) {
    final key = _libraryAlbumSearchCacheKey(album);

    final cached = _librarySearchTextCache[key];
    if (cached != null) return cached;

    final text = _libraryAlbumSearchText(album);
    _librarySearchTextCache[key] = text;
    return text;
  }

  String _libraryAlbumSearchText(Map<String, String> album) {
    final brain = _libraryBrain[album['id'] ?? ''] ?? const <String, String>{};
    final tracks = _albumTracksCache[album['id'] ?? ''] ?? const <drive.File>[];
    final trackText = <String>[];

    for (final track in tracks) {
      final cached = _metaStore.peekFresh(track) ?? _metaStore.peek(track);
      trackText.add(track.name ?? '');
      if (cached != null) {
        trackText.addAll([
          cached.title,
          cached.artist,
          cached.album ?? '',
          cached.year ?? '',
          cached.genre ?? '',
        ]);
      }
    }

    return [
      album['name'] ?? '',
      album['displayName'] ?? '',
      album['artist'] ?? '',
      album['genre'] ?? '',
      album['year'] ?? '',
      brain['displayName'] ?? '',
      brain['artist'] ?? '',
      brain['genre'] ?? '',
      brain['year'] ?? '',
      _artistAlbumFromFolder(album['name'] ?? '')['artist'] ?? '',
      _artistAlbumFromFolder(album['name'] ?? '')['album'] ?? '',
      ...trackText,
    ].join(' ').toLowerCase();
  }

  bool _libraryAlbumMatches(Map<String, String> album, String query) {
    if (query.isEmpty) return true;
    final words = query.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty);
    final haystack = _cachedLibraryAlbumSearchText(album);
    return words.every((word) => haystack.contains(word));
  }

  String _librarySongSearchText(Map<String, String> record) {
    return [
      record['title'] ?? '',
      record['artist'] ?? '',
      record['albumName'] ?? '',
      record['name'] ?? '',
      record['year'] ?? '',
      record['genre'] ?? '',
    ].join(' ').toLowerCase();
  }

  Widget _buildLibrarySearchBar(List<Color> colors,
          {required String hintText,
          TextEditingController? controller,
          ValueChanged<String>? onChanged,
          String? query}) =>
      _buildLibrarySearchBarFromPart(
        colors,
        hintText: hintText,
        controller: controller,
        onChanged: onChanged,
        query: query,
      );

  int _visibleArtistCount() {
    return _canonicalArtistNamesFromLibrary().length;
  }

  List<Map<String, String>> _cachedVisibleAlbumsForQuery(String query) {
    final cacheKey = [
      query,
      _librarySortMode,
      _libraryGridMode,
      _libraryViewMode,
      _albums.length,
      _libraryTrackIndex.length,
      _homeBrowseCacheVersion,
      _libraryBrowseCacheVersion,
    ].join('|');
    if (_cachedLibraryAlbumsKey == cacheKey) return _cachedVisibleLibraryAlbums;

    final visibleAlbums =
        _albums.where((album) => _libraryAlbumMatches(album, query)).toList();

    visibleAlbums.sort((a, b) {
      if (_librarySortMode == 'artist') {
        final aa = _libraryAlbumArtist(a).toLowerCase();
        final ba = _libraryAlbumArtist(b).toLowerCase();
        final byArtist = aa.compareTo(ba);
        if (byArtist != 0) return byArtist;
      }
      final at = _libraryAlbumListTitle(a);
      final bt = _libraryAlbumListTitle(b);
      // Numbers, punctuation and non-Latin titles form one "#" group at the
      // top: they used to be scattered between the letters (one heading per
      // digit or Japanese character) and, once grouped, sat past Z where they
      // were easy to miss.
      final aBucket = _libraryAlbumLetter(at) == '#' ? 0 : 1;
      final bBucket = _libraryAlbumLetter(bt) == '#' ? 0 : 1;
      if (aBucket != bBucket) return aBucket.compareTo(bBucket);
      final an = at.toLowerCase();
      final bn = bt.toLowerCase();
      if (_librarySortMode == 'za') return bn.compareTo(an);
      return an.compareTo(bn);
    });

    _cachedLibraryAlbumsKey = cacheKey;
    _cachedVisibleLibraryAlbums = visibleAlbums;
    return visibleAlbums;
  }

  ({List<Map<String, String>> records, List<drive.File> files})
      _cachedVisibleSongsForQuery(String query, {bool likedOnly = false}) {
    final cacheKey = [
      query,
      _libraryViewMode,
      _libraryTrackIndex.length,
      _albums.length,
      _likedTracksVersion,
      likedOnly,
      _libraryBrowseCacheVersion,
    ].join('|');
    if (_cachedLibrarySongsKey == cacheKey) {
      return (
        records: _cachedVisibleLibrarySongs,
        files: _cachedVisibleLibrarySongFiles,
      );
    }

    final visibleSongs = <Map<String, String>>[];
    for (final record in _libraryTrackIndex.values) {
      final recordKey = record['id'] ?? '';
      if (likedOnly && !(_likedTrackKeys.contains(recordKey))) continue;

      final searchText = _librarySongSearchText(record);
      if (query.isEmpty || searchText.contains(query)) {
        visibleSongs.add(record);
      }
    }

    visibleSongs.sort((a, b) {
      final at = a['title'] ?? a['name'] ?? '';
      final bt = b['title'] ?? b['name'] ?? '';
      return at.toLowerCase().compareTo(bt.toLowerCase());
    });

    final visibleSongFiles =
        visibleSongs.map((r) => _fileFromTrackIndexRecord(r)).toList();

    _cachedLibrarySongsKey = cacheKey;
    _cachedVisibleLibrarySongs = visibleSongs;
    _cachedVisibleLibrarySongFiles = visibleSongFiles;
    return (records: visibleSongs, files: visibleSongFiles);
  }

  Widget _buildSongsView(List<Color> colors, String query, Color bgColor,
          {bool likedOnly = false,
          String title = 'Songs',
          String subtitle = 'Search songs across all albums.',
          String scrollKey = 'library_songs_scroll'}) =>
      _buildSongsViewFromPart(
        colors,
        query,
        bgColor,
        likedOnly: likedOnly,
        title: title,
        subtitle: subtitle,
        scrollKey: scrollKey,
      );

  ({
    Map<String, List<Map<String, String>>> grouped,
    List<String> names,
    Map<String, int> albumCounts
  }) _cachedVisibleArtistsForQuery(String query) {
    final cacheKey = [
      query,
      _libraryViewMode,
      _libraryTrackIndex.length,
      _libraryBrowseCacheVersion,
    ].join('|');
    if (_cachedLibraryArtistsKey == cacheKey) {
      return (
        grouped: _cachedLibraryArtists,
        names: _cachedVisibleLibraryArtists,
        albumCounts: _cachedLibraryArtistAlbumCounts
      );
    }

    // Tracks and albums are folded into one bucket per *normalised* artist, so
    // "Slum Village" and "SLUM VILLAGE" (or "K.A.A.N." and "K.A.A.N") stop
    // showing as two artists that both list the same albums.
    final buckets = <String, List<Map<String, String>>>{};
    final votes = <String, Map<String, int>>{};

    void addArtist(String rawName, Map<String, String>? record) {
      final name = _normalizeArtistText(rawName);
      final key = _normalizedArtistKey(name);
      if (key.isEmpty) return;
      final tally = votes.putIfAbsent(key, () => <String, int>{});
      tally[name] = (tally[name] ?? 0) + 1;
      final bucket = buckets.putIfAbsent(key, () => <Map<String, String>>[]);
      if (record != null) bucket.add(record);
    }

    for (final record in _libraryTrackIndex.values) {
      final albumId = record['albumId'] ?? '';
      final brain = albumId.isNotEmpty ? _libraryBrain[albumId] : null;
      final artist = _canonicalArtistName(
        albumArtist: record['albumArtist'] ?? brain?['artist'] ?? '',
        trackArtist: record['artist'] ?? '',
        albumName: record['albumName'] ?? brain?['displayName'] ?? '',
      );
      if (artist.isEmpty) continue;
      addArtist(artist, record);
    }

    // The track index only knows artists from albums you have opened, which
    // left most of the library missing from Artists. The album index resolves
    // an artist for every album in one pass (see _albumArtistTitleIndex), so
    // fold those in and count albums per artist.
    final albumIndex = _albumArtistTitleIndex();
    final albumCountsByKey = <String, int>{};
    for (final entry in albumIndex.values) {
      final albumArtist = entry.artist.trim();
      if (albumArtist.isEmpty) continue;
      addArtist(albumArtist, null);
      final key = _normalizedArtistKey(albumArtist);
      albumCountsByKey[key] = (albumCountsByKey[key] ?? 0) + 1;
    }

    final artists = <String, List<Map<String, String>>>{};
    final albumCounts = <String, int>{};
    buckets.forEach((key, records) {
      final display = _artistDisplayName(key, votes[key] ?? const <String, int>{});
      artists.putIfAbsent(display, () => <Map<String, String>>[]).addAll(records);
      albumCounts[display] =
          (albumCounts[display] ?? 0) + (albumCountsByKey[key] ?? 0);
    });

    final visibleArtists = artists.keys
        .where((artist) =>
            query.isEmpty ||
            artist.toLowerCase().contains(query) ||
            (artists[artist] ?? const <Map<String, String>>[]).any(
                (record) => _artistSearchTextForRecord(record).contains(query)))
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    _cachedLibraryArtistsKey = cacheKey;
    _cachedLibraryArtists = artists;
    _cachedVisibleLibraryArtists = visibleArtists;
    _cachedLibraryArtistAlbumCounts = albumCounts;
    return (
      grouped: artists,
      names: visibleArtists,
      albumCounts: albumCounts
    );
  }

  /// Display name for an artist bucket: a hand-typed name wins, otherwise the
  /// most used spelling (ties go to the one with capitals: "Slum Village"
  /// rather than "slum village").
  String _artistDisplayName(String key, Map<String, int> votes) {
    final renamed = ArtistOverrideStore.nameForKey(key);
    if (renamed.isNotEmpty) return renamed;

    String best = '';
    var bestScore = -1.0;
    votes.forEach((name, count) {
      final capitals = name.replaceAll(RegExp(r'[^A-Z]'), '').length;
      final score = count + capitals / 1000;
      if (score > bestScore) {
        bestScore = score;
        best = name;
      }
    });
    return best.isEmpty ? key : best;
  }

  Widget _buildArtistsView(List<Color> colors, String query, Color bgColor) =>
      _buildArtistsViewFromPart(colors, query, bgColor);

  Widget buildLibraryTab() => buildLibraryTabFromPart();
}
