part of '../main.dart';

extension _LibraryArtistWidgetsExtension on _MainScreenState {
  Widget _buildArtistsViewFromPart(
      List<Color> colors, String query, Color bgColor) {
    final artistsCache = _cachedVisibleArtistsForQuery(query);
    final artists = artistsCache.grouped;
    final visibleArtists = artistsCache.names;
    final artistAlbumCounts = artistsCache.albumCounts;

    return RepaintBoundary(
        child: Container(
      color: bgColor,
      child: CustomScrollView(
        key: const PageStorageKey('library_artists_scroll'),
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 14),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLibraryChrome(
                    colors: colors,
                    title: 'Artists',
                    hintText: 'Search artists...',
                    countLabel: '${visibleArtists.length} artists',
                    showBack: true,
                  ),
                ],
              ),
            ),
          ),
          if (_libraryTrackIndex.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Song index is empty.',
                      style: _interStyle(
                          color: _textPri, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Indexed songs: ${_libraryTrackIndex.length}',
                      style: _interStyle(
                          color: _textSub, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Albums in library: ${_albums.length}',
                      style: _interStyle(
                          color: _textSub, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Open albums or run Library metadata scan to build the song list.',
                      style: _interStyle(
                          color: _textSub, fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _buildLibraryTrackIndex,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors[1],
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999)),
                      ),
                      child: Text('Build Song Index',
                          style:
                              _interStyle(fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            )
          else if (visibleArtists.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'No artists match that search.',
                      style: _interStyle(
                          color: _textPri, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () =>
                          _librarySetState(() => _libraryQuery = ''),
                      child: Text('Clear search',
                          style: _interStyle(
                              color: colors[1], fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              sliver: SliverFixedExtentList(
                itemExtent: 76,
                delegate: SliverChildBuilderDelegate((ctx, i) {
                  final artist = visibleArtists[i];
                  final records =
                      artists[artist] ?? const <Map<String, String>>[];
                  // Resolve photos as rows appear: Deezer plus the disk cache.
                  unawaited(_ensureArtistImageCached(artist));
                  return RepaintBoundary(
                    key: ValueKey('artist-$artist'),
                    child: _LibraryArtistRow(
                      artist: artist,
                      songCount: records.length,
                      albumCount: artistAlbumCounts[artist] ?? 0,
                      imageUrl: _artistPhotoFor(artist),
                      colors: colors,
                      isDarkMode: _isDarkMode,
                      onTap: () => _openLibraryArtistPage(artist),
                      onEdit: () => _openArtistEditor(artist),
                    ),
                  );
                }, childCount: visibleArtists.length),
              ),
            ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 170),
          ),
        ],
      ),
    ));
  }

  // ── Artist fixer ─────────────────────────────────────────────────────────
  // Wrong name or wrong picture: type the real name and/or pick an image by
  // hand. Stored per artist, so a rescan or a new Deezer lookup cannot undo it.
  Future<void> _openArtistEditor(String artistName) async {
    final key = _normalizedArtistKey(artistName);
    if (key.isEmpty || !mounted) return;

    final colors = _safeColors(_currentDynamicColors);
    final albums = _libraryAlbumsForArtistName(artistName);
    final artistCacheKey = _artistImageCacheKey(artistName);
    final nameController =
        TextEditingController(text: ArtistOverrideStore.nameForKey(key));
    final urlController =
        TextEditingController(text: ArtistOverrideStore.photoForKey(key));

    final sheetBg = _isDarkMode ? const Color(0xFF16161E) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : _lightText;
    final subColor = _isDarkMode ? _textSub : _lightSubtext;

    Future<void> apply({String? name, String? photo}) async {
      if (name != null) await ArtistOverrideStore.setName(key, name);
      if (photo != null) await ArtistOverrideStore.setPhoto(key, photo);
      // A new name or photo must not be blocked by an older failed lookup.
      _artistImageFailureCooldown.remove(artistCacheKey);
      _invalidateLibraryBrowseCache();
      if (mounted) setState(() {});
      _libraryUiVersion.value++;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final photo = (_artistPhotoFor(artistName) ?? '').trim();
            final usingOwnPhoto =
                ArtistOverrideStore.photoForKey(key).isNotEmpty;
            return Container(
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              padding: EdgeInsets.fromLTRB(
                  20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: subColor.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _ArtistAvatar(
                          artistName: artistName,
                          imageUrl: photo.isEmpty ? null : photo,
                          colors: colors,
                          size: 58,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                artistName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _interStyle(
                                  color: textColor,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${albums.length} ${albums.length == 1 ? 'album' : 'albums'}'
                                '${usingOwnPhoto ? ' · your photo' : ''}',
                                style: _interStyle(
                                  color: subColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text('Artist name',
                        style: _interStyle(
                            color: textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameController,
                      style: _interStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: artistName,
                        hintStyle: _interStyle(color: subColor, fontSize: 14),
                        filled: true,
                        fillColor: _isDarkMode
                            ? Colors.white.withOpacity(0.06)
                            : Colors.black.withOpacity(0.04),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () async {
                            await apply(name: nameController.text);
                            setSheetState(() {});
                          },
                          child: Text('Save name',
                              style: _interStyle(
                                  color: colors[1],
                                  fontWeight: FontWeight.w900)),
                        ),
                        TextButton(
                          onPressed: () async {
                            nameController.clear();
                            await apply(name: '');
                            setSheetState(() {});
                          },
                          child: Text('Reset name',
                              style: _interStyle(
                                  color: subColor, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('Photo',
                        style: _interStyle(
                            color: textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: urlController,
                      keyboardType: TextInputType.url,
                      style: _interStyle(color: textColor, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Paste an image URL',
                        hintStyle: _interStyle(color: subColor, fontSize: 13),
                        filled: true,
                        fillColor: _isDarkMode
                            ? Colors.white.withOpacity(0.06)
                            : Colors.black.withOpacity(0.04),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () async {
                            await apply(photo: urlController.text);
                            setSheetState(() {});
                          },
                          child: Text('Use URL',
                              style: _interStyle(
                                  color: colors[1],
                                  fontWeight: FontWeight.w900)),
                        ),
                        TextButton(
                          onPressed: () async {
                            urlController.clear();
                            await apply(photo: '');
                            setSheetState(() {});
                          },
                          child: Text('Automatic',
                              style: _interStyle(
                                  color: subColor, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    if (albums.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Or pick one of this artist\'s album covers',
                          style: _interStyle(
                              color: subColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 62,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: math.min(albums.length, 14),
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final cover = (albums[i]['cover'] ?? '').trim();
                            return GestureDetector(
                              onTap: () async {
                                if (cover.isEmpty) return;
                                urlController.text = cover;
                                await apply(photo: cover);
                                setSheetState(() {});
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 62,
                                  height: 62,
                                  child: cover.isEmpty
                                      ? _AlbumFallbackCover(
                                          name: albums[i]['displayName'] ??
                                              'Album',
                                          colors: colors,
                                          radius: 10,
                                          small: true,
                                        )
                                      : _coverImage(cover,
                                          cacheSize: _coverThumbDecodeSize),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'Wrong artist? Type the real name above and every album listed under this name moves with it.',
                      style: _interStyle(
                          color: subColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();
    urlController.dispose();
  }
}

drive.File _artistTrackFileFromRecord(Map<String, String> record) {
  final modifiedTime = int.tryParse(record['modifiedTime'] ?? '');
  return drive.File()
    ..id = record['id']
    ..name = record['name']
    ..mimeType = record['mimeType']
    ..thumbnailLink = record['thumbnailLink']
    ..size = record['size'] ?? '0'
    ..modifiedTime = modifiedTime != null
        ? DateTime.fromMillisecondsSinceEpoch(modifiedTime)
        : null;
}

int _artistRecordTrackNumber(Map<String, String> record) {
  return int.tryParse(record['trackNumber'] ?? '') ?? 9999;
}

int _artistRecordDiscNumber(Map<String, String> record) {
  return int.tryParse(record['discNumber'] ?? '') ?? 1;
}

List<Map<String, String>> _sortArtistRecords(
    List<Map<String, String>> records) {
  final sorted = List<Map<String, String>>.from(records);
  sorted.sort((a, b) {
    final aAlbum = (a['albumName'] ?? a['album'] ?? '').toLowerCase();
    final bAlbum = (b['albumName'] ?? b['album'] ?? '').toLowerCase();
    final albumCompare = aAlbum.compareTo(bAlbum);
    if (albumCompare != 0) return albumCompare;

    final discCompare =
        _artistRecordDiscNumber(a).compareTo(_artistRecordDiscNumber(b));
    if (discCompare != 0) return discCompare;

    final trackCompare =
        _artistRecordTrackNumber(a).compareTo(_artistRecordTrackNumber(b));
    if (trackCompare != 0) return trackCompare;

    final aTitle = (a['title'] ?? a['name'] ?? '').toLowerCase();
    final bTitle = (b['title'] ?? b['name'] ?? '').toLowerCase();
    return aTitle.compareTo(bTitle);
  });
  return sorted;
}

class _ArtistAvatar extends StatelessWidget {
  final String artistName;
  final String? imageUrl;
  final List<Color> colors;
  final double size;

  const _ArtistAvatar({
    required this.artistName,
    required this.imageUrl,
    required this.colors,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(colors);
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    final letter =
        artistName.trim().isNotEmpty ? artistName.trim()[0].toUpperCase() : '?';

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: safe,
          ),
        ),
        child: hasImage
            ? _coverImage(
                imageUrl!,
                fit: BoxFit.cover,
                cacheSize: size <= 64 ? 160 : 320,
                errorBuilder: (_, __, ___) => Center(
                  child: Text(
                    letter,
                    style: _interStyle(
                      fontSize: size * 0.42,
                      fontWeight: FontWeight.w900,
                      color: Colors.white.withOpacity(0.58),
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  letter,
                  style: _interStyle(
                    fontSize: size * 0.42,
                    fontWeight: FontWeight.w900,
                    color: Colors.white.withOpacity(0.58),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Shows the cached artist photo immediately and swaps in a freshly fetched one
/// when the lookup lands, so opening a profile never waits on the network.
class _ArtistPhotoResolver extends StatefulWidget {
  final String artistName;
  final String initialUrl;
  final Future<String?> Function(String artistName)? resolve;
  final List<Color> colors;
  final double size;

  const _ArtistPhotoResolver({
    required this.artistName,
    required this.initialUrl,
    required this.resolve,
    required this.colors,
    required this.size,
  });

  @override
  State<_ArtistPhotoResolver> createState() => _ArtistPhotoResolverState();
}

class _ArtistPhotoResolverState extends State<_ArtistPhotoResolver> {
  late String _url = widget.initialUrl;

  @override
  void initState() {
    super.initState();
    unawaited(_resolve());
  }

  Future<void> _resolve() async {
    final resolve = widget.resolve;
    if (resolve == null) return;
    final found = (await resolve(widget.artistName) ?? '').trim();
    if (!mounted || found.isEmpty || found == _url) return;
    setState(() => _url = found);
  }

  @override
  Widget build(BuildContext context) {
    final url = _url.trim();
    return _ArtistAvatar(
      artistName: widget.artistName,
      imageUrl: url.isEmpty ? null : url,
      colors: widget.colors,
      size: widget.size,
    );
  }
}

class _ArtistDetailPage extends StatelessWidget {
  final String artistName;
  final String artistImageUrl;
  final Future<String?> Function(String artistName)? resolveImage;
  final VoidCallback? onEditArtist;
  final List<Map<String, String>> artistAlbums;
  final List<Map<String, String>> artistTrackRecords;
  final bool isDarkMode;
  final List<Color> accentColors;
  final Future<void> Function(Map<String, String> album) onOpenAlbum;
  final Future<void> Function(
    drive.File file, {
    List<drive.File>? queue,
    int? idx,
    String? coverUrl,
    List<Color>? colors,
  }) onPlayTrack;

  const _ArtistDetailPage({
    required this.artistName,
    required this.artistImageUrl,
    this.resolveImage,
    this.onEditArtist,
    required this.artistAlbums,
    required this.artistTrackRecords,
    required this.isDarkMode,
    required this.accentColors,
    required this.onOpenAlbum,
    required this.onPlayTrack,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _safeColors(accentColors);
    final avatarSize = 112.0;
    final tracks = _sortArtistRecords(artistTrackRecords);
    final trackFiles = tracks.map(_artistTrackFileFromRecord).toList();
    final visibleAlbums = artistAlbums.toList()
      ..sort((a, b) {
        final an = (a['displayName'] ?? a['name'] ?? '').toLowerCase();
        final bn = (b['displayName'] ?? b['name'] ?? '').toLowerCase();
        return an.compareTo(bn);
      });

    return Scaffold(
      backgroundColor: isDarkMode ? _darkBg : _lightBg,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: isDarkMode ? Colors.white : _textPri,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Artist',
                        style: _interStyle(
                          color: isDarkMode ? Colors.white : _textPri,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (onEditArtist != null)
                      IconButton(
                        tooltip: 'Wrong artist or photo?',
                        onPressed: onEditArtist,
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          color: isDarkMode ? Colors.white : _textPri,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              sliver: SliverToBoxAdapter(
                child: GlassyContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      _ArtistPhotoResolver(
                        artistName: artistName,
                        initialUrl: artistImageUrl,
                        resolve: resolveImage,
                        colors: colors,
                        size: avatarSize,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              artistName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _interStyle(
                                color: isDarkMode ? Colors.white : _textPri,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${visibleAlbums.length} albums • ${tracks.length} songs',
                              style: _interStyle(
                                color: _textSub,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (visibleAlbums.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Albums',
                    style: _interStyle(
                      color: isDarkMode ? Colors.white : _textPri,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate((ctx, i) {
                    final album = visibleAlbums[i];
                    return _AlbumGridCard(
                      key: ValueKey(album['id'] ?? album['name']),
                      album: album,
                      onTap: () async {
                        Navigator.of(context).pop();
                        await onOpenAlbum(album);
                      },
                      isDarkMode: isDarkMode,
                    );
                  }, childCount: visibleAlbums.length),
                ),
              ),
            ],
            if (tracks.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Songs',
                    style: _interStyle(
                      color: isDarkMode ? Colors.white : _textPri,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 18),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((ctx, i) {
                    final record = tracks[i];
                    final file = trackFiles[i];
                    final coverUrl = record['albumCover'] ?? '';
                    return _TrackGlassTile(
                      key: ValueKey(record['id']),
                      track: file,
                      queue: trackFiles,
                      index: i,
                      coverUrl: coverUrl,
                      onTap: () {
                        unawaited(onPlayTrack(
                          file,
                          queue: trackFiles,
                          idx: i,
                          coverUrl: coverUrl,
                          colors: colors,
                        ));
                      },
                      isDarkMode: isDarkMode,
                    );
                  }, childCount: tracks.length),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }
}

class _LibraryArtistRow extends StatelessWidget {
  final String artist;
  final int songCount;
  final int albumCount;
  final String? imageUrl;
  final List<Color> colors;
  final bool isDarkMode;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  const _LibraryArtistRow({
    required this.artist,
    required this.songCount,
    required this.albumCount,
    required this.imageUrl,
    required this.colors,
    required this.isDarkMode,
    required this.onTap,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final subColor = isDarkMode ? _textSub : _lightSubtext;
    final parts = <String>[
      if (albumCount > 0) '$albumCount ${albumCount == 1 ? 'album' : 'albums'}',
      if (songCount > 0) '$songCount ${songCount == 1 ? 'song' : 'songs'}',
    ];

    return PressableScale(
      onTap: onTap,
      child: Container(
        height: 76,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: (isDarkMode ? Colors.white : Colors.black)
                  .withOpacity(0.06),
            ),
          ),
        ),
        child: Row(
          children: [
            _ArtistAvatar(
              artistName: artist,
              imageUrl: imageUrl,
              colors: colors,
              size: 52,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _interStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.white : _lightText,
                    ),
                  ),
                  if (parts.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      parts.join(' • '),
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
            IconButton(
              tooltip: 'Wrong artist or photo?',
              icon: Icon(Icons.more_horiz_rounded, color: subColor, size: 20),
              onPressed: onEdit,
            ),
          ],
        ),
      ),
    );
  }
}
