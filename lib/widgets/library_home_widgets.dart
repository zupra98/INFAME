part of '../main.dart';

/// Shared library chrome (header, filters, counts) plus the shelf-feed widgets
/// that make the library feel like a place with depth instead of four filters
/// over one flat list.
extension _LibraryHomeWidgetsExtension on _MainScreenState {
  // ── Cheap album index ────────────────────────────────────────────────────
  // _resolvedAlbumMap/_resolvedAlbumArtist walk the entire track index once per
  // album (O(albums x tracks)). Building a 113-album screen with it meant
  // hundreds of thousands of iterations per frame, which is why the library
  // and the artist list crawled. This builds the same information in one pass
  // over the tracks and then answers in O(1) per album.

  // Artist identity. Punctuation and invisible characters are folded away but
  // non-Latin letters are kept: the old ASCII-only strip made "K.A.A.N." and
  // "K.A.A.N" two artists (both listing the same albums) and could reduce a
  // Japanese name to nothing.
  String _normalizedArtistKey(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u200b-\u200f\u202a-\u202e\ufeff]'), '')
      .replaceAll('\u00a0', ' ')
      .replaceAll(
          RegExp(r'''[.,;:!?/\\|()\[\]{}<>"“”‘’`^~#*+=_–—-]+'''), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Map<String, ({String artist, String title})> _albumArtistTitleIndex() {
    // The scan and an album being opened both rewrite album['artist'] and
    // album['displayName'] in place, so stamp their sizes to catch that.
    var albumMetaStamp = 0;
    for (final album in _albums) {
      albumMetaStamp += (album['artist']?.length ?? 0) * 31 +
          (album['displayName']?.length ?? 0);
    }
    final cacheKey = [
      _albums.length,
      _libraryTrackIndex.length,
      _libraryBrowseCacheVersion,
      albumMetaStamp,
    ].join('|');
    final cached = _libraryAlbumIndexCache;
    if (cached != null && _libraryAlbumIndexCacheKey == cacheKey) {
      return cached;
    }

    // One pass over the tracks: album id -> tag artist / album name.
    final tagArtist = <String, String>{};
    final tagTitle = <String, String>{};
    for (final record in _libraryTrackIndex.values) {
      final id = (record['albumId'] ?? '').trim();
      if (id.isEmpty) continue;
      if (!tagArtist.containsKey(id)) {
        final artist =
            (record['albumArtist'] ?? record['artist'] ?? '').trim();
        if (artist.isNotEmpty) tagArtist[id] = artist;
      }
      if (!tagTitle.containsKey(id)) {
        final title = (record['albumName'] ?? '').trim();
        if (title.isNotEmpty) tagTitle[id] = title;
      }
    }

    final index = <String, ({String artist, String title})>{};
    for (final album in _albums) {
      final key = _albumCacheKey(album, source: 'artist_index');
      final id = (album['id'] ?? '').trim();
      // parseFolderName owns the halves. This only chooses the sources, in
      // order: hand override > saved artist/title (tags, from opening the album
      // or the metadata scan) > track tags > the folder. Tags tell the parser
      // which side of this album's folder is which, so no majority vote and no
      // extra guessing passes are needed here.
      final savedArtist = _cleanBrainValue(album['artist']);
      final savedTitle = _cleanBrainValue(album['displayName']);
      final brain = _libraryBrain[id];
      final knownArtist = _firstNonEmptyString([
        savedArtist,
        tagArtist[id] ?? '',
        _cleanBrainValue(brain?['artist']),
      ]);
      final knownTitle = _firstNonEmptyString([
        tagTitle[id] ?? '',
        savedTitle,
      ]);
      final parsed = parseFolderName(
        album['name'] ?? '',
        tagArtist: knownArtist,
        tagTitle: knownTitle,
      );

      var artist = (_overrideForAlbum(album)['artist'] ?? '').trim();
      if (!_isUsableArtist(artist)) artist = knownArtist;
      if (!_isUsableArtist(artist)) artist = parsed.artist;

      var title = knownTitle;
      if (title.isEmpty || _isWeakAlbumDisplayTitle(title, artist: artist)) {
        title = _cleanBrainValue(brain?['displayName']);
      }
      if (title.isEmpty || _isWeakAlbumDisplayTitle(title, artist: artist)) {
        title = parsed.album;
      }
      if (title.isEmpty) title = (album['name'] ?? '').trim();
      final titleKey = _normalizedArtistKey(title);

      final canonical = _canonicalArtistName(
        albumArtist: artist,
        trackArtist: '',
        albumName: '',
      );
      final usable = _isUsableArtist(canonical) &&
          _normalizedArtistKey(canonical) != titleKey;
      // A hand-typed name applies to every album of that artist, so the whole
      // group moves (and merges with the real one) instead of just the label
      // changing.
      final renamed = usable
          ? ArtistOverrideStore.nameForKey(_normalizedArtistKey(canonical))
          : '';

      index[key] = (
        artist: usable ? (renamed.isNotEmpty ? renamed : canonical) : '',
        title: title,
      );
    }

    _libraryAlbumIndexCache = index;
    _libraryAlbumIndexCacheKey = cacheKey;
    return index;
  }

  String _albumIndexedArtist(Map<String, String> album) {
    final key = _albumCacheKey(album, source: 'artist_index_lookup');
    return _albumArtistTitleIndex()[key]?.artist ?? '';
  }

  /// The title the album list prints. Sorting and the A-Z letters use this too,
  /// so a row can never sit under a letter taken from a different string.
  String _libraryAlbumListTitle(Map<String, String> album) {
    final key = _albumCacheKey(album, source: 'album_list_title');
    final indexed = (_albumArtistTitleIndex()[key]?.title ?? '').trim();
    return indexed.isNotEmpty ? indexed : _libraryAlbumTitle(album);
  }

  /// A-Z heading for an album title. Digits, punctuation and non-Latin titles
  /// all share one "#" bucket instead of each starting its own heading — three
  /// Japanese titles used to produce three stray one-letter headers.
  String _libraryAlbumLetter(String title) {
    final trimmed = title.trimLeft();
    if (trimmed.isEmpty) return '#';
    final first = String.fromCharCode(trimmed.runes.first).toUpperCase();
    return RegExp(r'^[A-Z]$').hasMatch(first) ? first : '#';
  }
  // ── Chrome ───────────────────────────────────────────────────────────────
  Widget _buildLibraryChrome({
    required List<Color> colors,
    required String title,
    required String hintText,
    String? countLabel,
    bool showDensityToggle = false,
    bool showBack = false,
  }) {
    final subColor = _isDarkMode ? _textSub : _lightSubtext;
    final itemColor = _isDarkMode ? _textPri : _lightText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (showBack)
              IconButton(
                tooltip: 'Back',
                icon:
                    Icon(Icons.arrow_back_rounded, color: itemColor, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            Expanded(
              child: _buildGradientText(title, size: 28, spacing: -1.2),
            ),
            if (showDensityToggle)
              IconButton(
                tooltip: _libraryGridMode ? 'List view' : 'Grid view',
                icon: Icon(
                  _libraryGridMode
                      ? Icons.view_agenda_rounded
                      : Icons.grid_view_rounded,
                  color: subColor,
                  size: 21,
                ),
                onPressed: () {
                  _librarySetState(
                      () => _libraryGridMode = !_libraryGridMode);
                  _saveUiPreferences();
                },
              ),
            PopupMenuButton<String>(
              tooltip: 'Sort library',
              icon: Icon(Icons.sort_rounded, color: subColor, size: 21),
              color: _isDarkMode ? const Color(0xFF1A1A22) : Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              onSelected: (value) {
                _librarySetState(() => _librarySortMode = value);
                _saveUiPreferences();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                    value: 'az',
                    child: Text('A–Z',
                        style: _interStyle(color: itemColor, fontSize: 14))),
                PopupMenuItem(
                    value: 'za',
                    child: Text('Z–A',
                        style: _interStyle(color: itemColor, fontSize: 14))),
                PopupMenuItem(
                    value: 'artist',
                    child: Text('By artist',
                        style: _interStyle(color: itemColor, fontSize: 14))),
              ],
            ),
            IconButton(
              tooltip: _librarySearchOpen ? 'Hide search' : 'Search library',
              icon: Icon(
                _librarySearchOpen
                    ? Icons.search_off_rounded
                    : Icons.search_rounded,
                color: subColor,
                size: 21,
              ),
              onPressed: () =>
                  _librarySetState(() => _librarySearchOpen = !_librarySearchOpen),
            ),
          ],
        ),
        if (_librarySearchOpen) ...[
          const SizedBox(height: 12),
          _buildLibrarySearchBar(colors, hintText: hintText),
        ],
        if (countLabel != null) ...[
          const SizedBox(height: 14),
          Text(
            countLabel,
            style: _interStyle(
              color: subColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLibrarySectionTitle(String title,
      {String? count, VoidCallback? onTap}) {
    final itemColor = _isDarkMode ? _textPri : _lightText;
    final subColor = _isDarkMode ? _textSub : _lightSubtext;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title,
              style: _interStyle(
                color: itemColor,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (count != null)
            Text(
              count,
              style: _interStyle(
                color: subColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (onTap != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.chevron_right_rounded,
                color: subColor,
                size: 20,
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: row,
    );
  }

  // ── Shelves ──────────────────────────────────────────────────────────────
  List<Widget> _buildLibraryShelfSlivers(List<Color> colors) {
    final slivers = <Widget>[];
    final artistNames = _cachedVisibleArtistsForQuery('').names;
    final likedCount = _likedTrackKeys.length;
    final songCount = _libraryTrackIndex.length;

    if (likedCount > 0) {
      slivers.add(SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: _LibraryShortcutCard(
            icon: Icons.favorite_rounded,
            title: 'Liked songs',
            subtitle: '$likedCount ${likedCount == 1 ? 'song' : 'songs'}',
            gradient: _isDarkMode
                ? const [Color(0xFF3A1240), Color(0xFF17091F)]
                : const [Color(0xFFFFE0F2), Color(0xFFFFF4FA)],
            iconGradient: const [_pink, _neonPurple],
            isDarkMode: _isDarkMode,
            onTap: () => _openLibrarySection('liked'),
          ),
        ),
      ));
    }

    if (songCount > 0) {
      slivers.add(SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: _LibraryShortcutCard(
            icon: Icons.queue_music_rounded,
            title: 'All songs',
            subtitle: '$songCount ${songCount == 1 ? 'song' : 'songs'}',
            gradient: _isDarkMode
                ? const [Color(0xFF10233F), Color(0xFF0B1020)]
                : const [Color(0xFFE3F0FF), Color(0xFFF7FBFF)],
            iconGradient: const [Color(0xFF5AC8FA), _neonPurple],
            isDarkMode: _isDarkMode,
            onTap: () => _openLibrarySection('songs'),
          ),
        ),
      ));
    }

    slivers.add(SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
        child: _LibraryShortcutCard(
          icon: Icons.playlist_play_rounded,
          title: 'Playlists',
          subtitle: _playlists.isEmpty
              ? 'Make your first one'
              : '${_playlists.length} ${_playlists.length == 1 ? 'playlist' : 'playlists'}',
          gradient: _isDarkMode
              ? const [Color(0xFF2A1A3F), Color(0xFF140B1F)]
              : const [Color(0xFFEDE0FF), Color(0xFFF9F4FF)],
          iconGradient: const [_neonPurple, _pink],
          isDarkMode: _isDarkMode,
          onTap: () => unawaited(_openPlaylistsPage()),
        ),
      ),
    ));

    if (artistNames.isNotEmpty) {
      final railNames = artistNames.take(14).toList();
      slivers.add(SliverToBoxAdapter(
          child: _buildLibrarySectionTitle('Artists',
              count: '${artistNames.length}',
              onTap: () => _openLibrarySection('artists'))));
      slivers.add(SliverToBoxAdapter(
        child: SizedBox(
          height: 130,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: railNames.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (_, i) {
              final name = railNames[i];
              // Photos arrive as the rail appears; the tile falls back to album
              // art until the lookup lands.
              unawaited(_ensureArtistImageCached(name));
              return _LibraryArtistRailTile(
                name: name,
                albums: _libraryAlbumsForArtistName(name),
                imageUrl: _artistPhotoFor(name),
                isDarkMode: _isDarkMode,
                onTap: () => _openLibraryArtistPage(name),
              );
            },
          ),
        ),
      ));
    }

    return slivers;
  }

  List<Map<String, String>> _libraryAlbumsForArtistName(String artistName) {
    final target = _normalizedArtistKey(artistName);
    final result = <Map<String, String>>[];
    for (final album in _albums) {
      final key = _albumCacheKey(album, source: 'artist_albums');
      final meta = _albumArtistTitleIndex()[key];
      if (meta == null) continue;
      if (_normalizedArtistKey(meta.artist) != target) continue;
      result.add(_libraryResolvedAlbumEntry(album));
    }
    return result;
  }

  Future<void> _openLibraryArtistPage(String artistName) async {
    final cache = _cachedVisibleArtistsForQuery('');
    final records =
        List<Map<String, String>>.from(cache.grouped[artistName] ?? const []);
    final albums = _libraryAlbumsForArtistName(artistName);
    final albumCover = albums.isNotEmpty ? (albums.first['cover'] ?? '') : '';
    final cachedPhoto = (_artistPhotoFor(artistName) ?? '').trim();
    if (cachedPhoto.isEmpty) {
      unawaited(_ensureArtistImageCached(artistName));
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ArtistDetailPage(
          artistName: artistName,
          artistImageUrl: cachedPhoto.isNotEmpty ? cachedPhoto : albumCover,
          resolveImage: _ensureArtistImageCached,
          onEditArtist: () => _openArtistEditor(artistName),
          artistAlbums: albums,
          artistTrackRecords: records,
          isDarkMode: _isDarkMode,
          accentColors: _safeColors(_currentDynamicColors),
          onOpenAlbum: (album) => _openAlbum(album),
          onPlayTrack: (file, {queue, idx, coverUrl, colors}) =>
              _playSong(
            file,
            queue: queue,
            idx: idx,
            coverUrl: coverUrl,
            colors: colors,
          ),
        ),
      ),
    );
  }

  // ── Section routes ───────────────────────────────────────────────────────
  // The library is one page now. Liked songs, Artists and Songs open as real
  // routes, so they get a back arrow and Android back returns to the feed
  // instead of leaving the app.
  Future<void> _openLibrarySection(String section) async {
    if (!mounted) return;
    final background = _isDarkMode ? _darkBg : _lightBg;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _LibrarySectionPage(
          listenable: _libraryUiVersion,
          background: background,
          builder: () {
            final colors = _safeColors(_currentDynamicColors);
            final query = _libraryQuery.trim().toLowerCase();
            final bgColor = _isDarkMode ? _darkBg : _lightBg;
            if (section == 'liked') {
              return _buildLikedViewFromPart(colors, query, bgColor);
            }
            if (section == 'songs') {
              return _buildSongsView(colors, query, bgColor);
            }
            return _buildArtistsView(colors, query, bgColor);
          },
        ),
      ),
    );
  }

  // ── Album content ────────────────────────────────────────────────────────
  Map<String, String> _libraryResolvedAlbumEntry(Map<String, String> album) {
    final key = _albumCacheKey(album, source: 'library_entry');
    final meta = _albumArtistTitleIndex()[key];
    final brain = _libraryBrain[album['id'] ?? ''];
    final merged = Map<String, String>.from(album);
    merged['id'] = key;
    final artist = (meta?.artist ?? '').trim();
    merged['artist'] = artist.isNotEmpty
        ? artist
        : _libraryAlbumArtist(album);
    merged['displayName'] =
        (meta?.title ?? '').isNotEmpty ? meta!.title : _libraryAlbumTitle(album);
    // Artwork picked from a source always wins over tag art, and it is looked
    // up separately because a scan can rewrite the album's own cover field.
    final chosenCover = _chosenCoverFor(album);
    final overrideCover = (_overrideForAlbum(album)['cover'] ?? '').trim();
    if (chosenCover.isNotEmpty) {
      merged['cover'] = chosenCover;
    } else if (overrideCover.isNotEmpty) {
      merged['cover'] = overrideCover;
    } else if ((merged['cover'] ?? '').isEmpty) {
      merged['cover'] = brain?['cover'] ?? '';
    }
    return merged;
  }

  Widget _buildLibraryAlbumContent(
      List<Map<String, String>> visibleAlbums, List<Color> colors) {
    if (_libraryGridMode) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 18,
            childAspectRatio: 0.76,
          ),
          delegate: SliverChildBuilderDelegate((ctx, i) {
            final album = visibleAlbums[i];
            final merged = _libraryResolvedAlbumEntry(album);
            return FadeSlideIn(
              key: ValueKey('library-grid-${album['id'] ?? album['name']}'),
              child: _AlbumGridCard(
                key: ValueKey(album['id'] ?? album['name']),
                album: merged,
                onTap: () => _openAlbum(album),
                isDarkMode: _isDarkMode,
              ),
            );
          }, childCount: visibleAlbums.length),
        ),
      );
    }

    final sections = <Object>[];
    String? lastLetter;
    for (final album in visibleAlbums) {
      final title = _libraryAlbumListTitle(album);
      final letter = _libraryAlbumLetter(title);
      if (_librarySortMode != 'artist' && letter != lastLetter) {
        sections.add(letter);
        lastLetter = letter;
      }
      sections.add(album);
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((ctx, i) {
          final entry = sections[i];
          if (entry is String) {
            return _LibraryLetterHeader(letter: entry);
          }
          final album = entry as Map<String, String>;
          final merged = _libraryResolvedAlbumEntry(album);
          return _LibraryAlbumRow(
            key: ValueKey('library-row-${album['id'] ?? album['name']}'),
            title: merged['displayName'] ?? merged['name'] ?? 'Album',
            artist: merged['artist'] ?? '',
            year: merged['year'] ?? '',
            coverUrl: merged['cover'] ?? '',
            isDarkMode: _isDarkMode,
            onTap: () => _openAlbum(album),
          );
        }, childCount: sections.length),
      ),
    );
  }
}

/// A tappable card that opens a library section route. Liked songs and All
/// songs both use it, so the feed has one look instead of a chip rail.
class _LibraryShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final List<Color> iconGradient;
  final bool isDarkMode;
  final VoidCallback onTap;

  const _LibraryShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.iconGradient,
    required this.isDarkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? Colors.white : _lightText;
    return PressableScale(
      onTap: onTap,
      child: Container(
        height: 74,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: gradient,
          ),
          border: Border.all(
            color: (isDarkMode ? Colors.white : Colors.black).withOpacity(0.08),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: iconGradient,
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _interStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: _interStyle(
                      color: textColor.withOpacity(0.62),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: textColor.withOpacity(0.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryArtistRailTile extends StatelessWidget {
  final String name;
  final List<Map<String, String>> albums;
  final String? imageUrl;
  final bool isDarkMode;
  final VoidCallback onTap;

  const _LibraryArtistRailTile({
    required this.name,
    required this.albums,
    required this.imageUrl,
    required this.isDarkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final photo = (imageUrl ?? '').trim();
    final cover = photo.isNotEmpty
        ? photo
        : (albums.isNotEmpty ? (albums.first['cover'] ?? '') : '');
    final gradient = getAlbumGradient(name);
    return SizedBox(
      width: 92,
      child: PressableScale(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                ),
              ),
              child: ClipOval(
                child: cover.isNotEmpty
                    ? _coverImage(
                        cover,
                        fit: BoxFit.cover,
                        cacheSize: _coverTileDecodeSize,
                        errorBuilder: (_, __, ___) => _AlbumFallbackCover(
                          name: name,
                          colors: gradient,
                          radius: 42,
                          small: true,
                        ),
                      )
                    : _AlbumFallbackCover(
                        name: name,
                        colors: gradient,
                        radius: 42,
                        small: true,
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _interStyle(
                color: isDarkMode ? Colors.white : _lightText,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen host for a library section. It listens to the library UI version
/// so search, sort and density changes rebuild it exactly like they did when
/// the sections lived inside the library tab.
class _LibrarySectionPage extends StatelessWidget {
  final Listenable listenable;
  final Widget Function() builder;
  final Color background;

  const _LibrarySectionPage({
    required this.listenable,
    required this.builder,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: listenable,
          builder: (_, __) => builder(),
        ),
      ),
    );
  }
}

class _LibraryLetterHeader extends StatelessWidget {
  final String letter;

  const _LibraryLetterHeader({required this.letter});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 0, 8),
      child: Text(
        letter,
        style: _interStyle(
          color: _neonPurple.withOpacity(0.9),
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.6,
        ),
      ),
    );
  }
}

class _LibraryAlbumRow extends StatelessWidget {
  final String title;
  final String artist;
  final String year;
  final String coverUrl;
  final bool isDarkMode;
  final VoidCallback onTap;

  const _LibraryAlbumRow({
    Key? key,
    required this.title,
    required this.artist,
    required this.year,
    required this.coverUrl,
    required this.isDarkMode,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final gradient = getAlbumGradient(title);
    final subColor = isDarkMode ? _textSub : _lightSubtext;
    final subtitle = [artist, year].where((s) => s.isNotEmpty).join(' • ');

    return PressableScale(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(kArtworkRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(kArtworkRadius),
                    child: coverUrl.isNotEmpty
                        ? _coverImage(
                            coverUrl,
                            fit: BoxFit.cover,
                            cacheSize: _coverTileDecodeSize,
                            errorBuilder: (_, __, ___) => _AlbumFallbackCover(
                              name: title,
                              colors: gradient,
                              radius: kArtworkRadius,
                              small: true,
                            ),
                          )
                        : _AlbumFallbackCover(
                            name: title,
                            colors: gradient,
                            radius: kArtworkRadius,
                            small: true,
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _interStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: isDarkMode ? Colors.white : _lightText,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _interStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: subColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: (isDarkMode ? Colors.white : Colors.black)
                .withOpacity(0.06),
          ),
        ],
      ),
    );
  }
}

class _LibraryShelfRail extends StatelessWidget {
  final List<Map<String, String>> albums;
  final ValueChanged<Map<String, String>> onTap;
  final bool isDarkMode;

  const _LibraryShelfRail({
    required this.albums,
    required this.onTap,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 156,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: albums.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final album = albums[index];
          final title = album['displayName'] ?? album['name'] ?? 'Album';
          final artist = album['artist'] ?? '';
          final coverUrl = album['cover'] ?? '';
          final gradient = getAlbumGradient(title);
          return SizedBox(
            width: 108,
            child: PressableScale(
              onTap: () => onTap(album),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 108,
                      height: 108,
                      child: coverUrl.isNotEmpty
                          ? _coverImage(
                              coverUrl,
                              fit: BoxFit.cover,
                              cacheSize: _coverTileDecodeSize,
                              errorBuilder: (_, __, ___) => _AlbumFallbackCover(
                                name: title,
                                colors: gradient,
                                radius: 14,
                                small: true,
                              ),
                            )
                          : _AlbumFallbackCover(
                              name: title,
                              colors: gradient,
                              radius: 14,
                              small: true,
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _interStyle(
                      color: isDarkMode ? Colors.white : _lightText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (artist.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _interStyle(
                        color: isDarkMode ? _textSub : _lightSubtext,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
