part of '../main.dart';

extension _LibraryAlbumWidgetsExtension on _MainScreenState {
  Widget buildLibraryTabFromPart() {
    final stopwatch = Stopwatch()..start();
    final colors = _safeColors(_currentDynamicColors);
    final query = _libraryQuery.trim().toLowerCase();
    final bgColor = _isDarkMode ? _darkBg : _lightBg;

    // One library page: the shelf feed. Liked songs, Artists and Songs are
    // pushed routes (see _openLibrarySection), so this always renders "For you"
    // with the album list underneath, filtered by the search box when open.
    final visibleAlbums = _cachedVisibleAlbumsForQuery(query);
    final showShelves = query.isEmpty;

    final page = RepaintBoundary(
      child: Container(
        color: bgColor,
        child: CustomScrollView(
          key: const PageStorageKey('library_tab_scroll'),
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _buildLibraryChrome(
                  colors: colors,
                  title: 'Your Library',
                  hintText: 'Search albums, artists, songs, years...',
                  showDensityToggle: true,
                ),
              ),
            ),
            if (_loadingSaved || _isScanning)
              const SliverFillRemaining(
                child: Center(
                    child: CircularProgressIndicator(color: _accentDefault)),
              )
            else if (_albums.isEmpty)
              const SliverFillRemaining(
                child: Center(
                    child: Text('Library is empty.',
                        style: TextStyle(color: _textSub))),
              )
            else if (visibleAlbums.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Nothing matches that search.',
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
            else ...[
              if (showShelves) ..._buildLibraryShelfSlivers(colors),
              SliverToBoxAdapter(
                child: _buildLibrarySectionTitle(
                  'All albums',
                  count: '${visibleAlbums.length}',
                ),
              ),
              _buildLibraryAlbumContent(visibleAlbums, colors),
              const SliverToBoxAdapter(child: SizedBox(height: 140)),
            ],
          ],
        ),
      ),
    );

    assert(() {
      _verboseUiLog(
          'Library build (albums): ${stopwatch.elapsedMicroseconds}us');
      return true;
    }());
    return page;
  }
}
