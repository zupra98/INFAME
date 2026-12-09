part of '../main.dart';

extension _AlbumDetailWidgetsExtension on _MainScreenState {
  Widget _buildAlbumViewFromPart() {
    final album = _resolvedAlbumMap(_viewingAlbum!);
    final albumId = album['id'] ?? '';
    final brain = _libraryBrain[albumId] ?? <String, String>{};
    final albumName = album['displayName'] ?? album['name'] ?? 'Unknown Album';
    final override = _overrideForAlbum(_viewingAlbum!);
    final overrideArtist = (override['artist'] ?? '').trim();
    final artist = overrideArtist.isNotEmpty
        ? overrideArtist
        : (album['artist'] ?? '');
    final year =
        (override['year'] ?? brain['year'] ?? album['year'] ?? '')
            .trim();
    final genre =
        (override['genre'] ?? brain['genre'] ?? album['genre'] ?? '')
            .trim();
    final coverUrl = album['cover'] ?? brain['cover'] ?? '';
    final colors = _safeColors(_currentDynamicColors);
    // The page keeps its own colours: an album that is not playing still looks
    // like itself behind its cover, while the room keeps the playing album's
    // colour. Once the cover is read the cache holds those colours.
    final pagePalette = _albumColorCache[albumId];
    final pageIsColoured = !_isStalePaletteEntry(pagePalette);
    final accentColor =
        _albumAccent(pageIsColoured ? pagePalette! : colors, _isDarkMode);
    final glowColor = pageIsColoured ? accentColor : _paletteGlowSecondary;
    final fallbackGradient = getAlbumGradient(albumName);
    final albumDetails = [
      if (artist.trim().isNotEmpty) artist.trim(),
      if (year.trim().isNotEmpty) year.trim(),
      if (genre.trim().isNotEmpty) genre.trim(),
    ].join(' • ');

    // Calculate enhanced metadata from tracks
    String enhancedAlbumInfo = '';
    if (_albumTracks.isNotEmpty) {
      final infoParts = <String>[];

      // Artist from metadata or brain
      String metadataArtist = '';
      for (final track in _albumTracks) {
        final meta = _metaStore.peekFresh(track) ?? _metaStore.peek(track);
        if (meta != null && meta.artist.isNotEmpty) {
          metadataArtist = meta.artist;
          break;
        }
      }
      final displayArtist = overrideArtist.isNotEmpty
          ? overrideArtist
          : (metadataArtist.isNotEmpty ? metadataArtist : artist);
      if (displayArtist.trim().isNotEmpty) infoParts.add(displayArtist.trim());

      // Year from metadata or brain
      String metadataYear = '';
      for (final track in _albumTracks) {
        final meta = _metaStore.peekFresh(track) ?? _metaStore.peek(track);
        if (meta != null) {
          if (meta.year != null && meta.year!.length >= 4) {
            final yearMatch = RegExp(r'\d{4}').firstMatch(meta.year!);
            if (yearMatch != null) {
              metadataYear = yearMatch.group(0)!;
              break;
            }
          }
        }
      }
      final displayYear = metadataYear.isNotEmpty ? metadataYear : year;
      if (displayYear.trim().isNotEmpty) infoParts.add(displayYear.trim());

      // Genre from metadata or brain
      String metadataGenre = '';
      for (final track in _albumTracks) {
        final meta = _metaStore.peekFresh(track) ?? _metaStore.peek(track);
        if (meta != null && meta.genre != null && meta.genre!.isNotEmpty) {
          metadataGenre = meta.genre!;
          break;
        }
      }
      final displayGenre = metadataGenre.isNotEmpty ? metadataGenre : genre;
      if (displayGenre.trim().isNotEmpty) infoParts.add(displayGenre.trim());

      // Track count
      final trackCount = _albumTracks.length;
      infoParts.add(trackCount == 1 ? '1 track' : '$trackCount tracks');

      enhancedAlbumInfo = infoParts.join(' • ');
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          pinned: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _textPri),
            onPressed: _closeAlbum,
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded, color: _textPri),
              color: const Color(0xFF1A1A22),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              onSelected: (value) {
                if (value == 'metadata_source') {
                  _showMetadataSourcePicker();
                } else if (value == 'choose_artwork') {
                  _showArtworkSourcePicker();
                } else if (value == 'refresh_cover') {
                  _refreshCurrentAlbumCover();
                } else if (value == 'fix_artist') {
                  _showAlbumArtistFixDialog();
                } else if (value == 'remove_album') {
                  _removeCurrentAlbumFromLibrary();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'metadata_source',
                  child: Row(
                    children: [
                      Icon(Icons.travel_explore_rounded,
                          color: glowColor, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        'Choose metadata source',
                        style: _interStyle(
                          color: _textPri,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'choose_artwork',
                  child: Row(
                    children: [
                      Icon(Icons.image_search_rounded,
                          color: glowColor, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        'Choose artwork source',
                        style: _interStyle(
                          color: _textPri,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'fix_artist',
                  child: Row(
                    children: [
                      Icon(Icons.person_search_rounded,
                          color: glowColor, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        'Fix album artist',
                        style: _interStyle(
                          color: _textPri,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'remove_album',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline_rounded,
                          color: Colors.redAccent, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        'Remove from app library',
                        style: _interStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () =>
                      _showCoverZoom('album_hero_$albumName', coverUrl, colors),
                  child: Hero(
                    tag: 'album_hero_$albumName',
                    child: Container(
                      width: 154,
                      height: 154,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(kArtworkRadius),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [glowColor, glowColor.withOpacity(0.7)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: glowColor.withOpacity(0.42),
                            blurRadius: 34,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: coverUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(kArtworkRadius),
                              child: _coverImage(
                                coverUrl,
                                fit: BoxFit.cover,
                                cacheSize: _coverLargeDecodeSize,
                                errorBuilder: (_, __, ___) =>
                                    _AlbumFallbackCover(
                                  name: albumName,
                                  colors: fallbackGradient,
                                  radius: kArtworkRadius,
                                ),
                              ),
                            )
                          : _AlbumFallbackCover(
                              name: albumName,
                              colors: fallbackGradient,
                              radius: kArtworkRadius,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  albumName,
                  style: _interStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: _isDarkMode ? Colors.white : _neonMagenta,
                    height: 1.04,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  enhancedAlbumInfo.isNotEmpty
                      ? enhancedAlbumInfo
                      : (albumDetails.isNotEmpty
                          ? albumDetails
                          : 'Album • Drive Library'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _interStyle(
                    color: _isDarkMode
                        ? const Color(0xFFFFB6E1).withOpacity(0.9)
                        : Colors.black.withOpacity(0.85),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _AlbumActionButton(
                        icon: Icons.play_arrow_rounded,
                        label: 'Play',
                        accent: accentColor,
                        primary: true,
                        onTap: () => _playCurrentAlbum(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AlbumActionButton(
                        icon: Icons.shuffle_rounded,
                        label: 'Shuffle',
                        accent: accentColor,
                        onTap: () => _playCurrentAlbum(shuffle: true),
                      ),
                    ),
                    // Cover picking lives in the album's 3-dot menu, not here.
                  ],
                ),
                const SizedBox(height: 18),
                if (_albumMetadataLoading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: glowColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Loading album metadata $_albumMetadataDone/$_albumMetadataTotal',
                              style: _interStyle(
                                color: _textSub,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _albumMetadataTotal > 0
                                ? (_albumMetadataDone / _albumMetadataTotal)
                                    .clamp(0.0, 1.0)
                                : null,
                            minHeight: 4,
                            backgroundColor: accentColor.withOpacity(0.16),
                            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        if (_loadingAlbum)
          SliverFillRemaining(
            child: Center(
              child: CircularProgressIndicator(
                color: accentColor,
              ),
            ),
          )
        else if (_albumTracks.isEmpty)
          const SliverFillRemaining(
            child: Center(
              child: Text('No tracks found in this album.',
                  style: TextStyle(color: _textSub)),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 0),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((ctx, i) {
                return _TrackGlassTile(
                  key: ValueKey(DriveUtils.effectiveId(_albumTracks[i])),
                  track: _albumTracks[i],
                  queue: _albumTracks,
                  index: i,
                  coverUrl: coverUrl,
                  durationText: _trackDurationLabel(_albumTracks[i]),
                  isLiked: _isTrackLiked(_albumTracks[i]),
                  onTap: () => _playSong(
                    _albumTracks[i],
                    queue: _albumTracks,
                    idx: i,
                    coverUrl: coverUrl,
                    colors: colors,
                  ),
                  onToggleLiked: () => _toggleLikedTrack(_albumTracks[i]),
                  onPlayNext: () => _addTracksPlayNext([_albumTracks[i]]),
                  onAddToQueue: () => _addTracksToQueueEnd([_albumTracks[i]]),
                  isDarkMode: _isDarkMode,
                );
              }, childCount: _albumTracks.length),
            ),
          ),
        const SliverToBoxAdapter(
          child: SizedBox(height: 170),
        ),
      ],
    );
  }

  // ── Home Tab ──────────────────────────────────────────────────────────────
}
