part of '../main.dart';

extension BuildHomeTabExtension on _MainScreenState {
  ({
    List<Map<String, String>> recent,
    List<Map<String, String>> played,
    List<Map<String, String>> library,
    List<Map<String, String>> explore,
    List<Map<String, String>> heavy
  }) _cachedHomeTabData() {
    final cacheKey = [
      _albums.length,
      _libraryBrain.length,
      _playHistory.length,
      _homeShowContinue,
      _homeShowArtists,
      _homeShowDiscovery,
      _homeBrowseCacheVersion,
      _shuffledExploreAlbums.length,
    ].join('|');

    if (_cachedHomeListKey == cacheKey) {
      return (
        recent: _cachedRecentBrainAlbums,
        played: _cachedLastPlayedAlbums,
        library: _cachedHomeLibraryAlbums,
        explore: _cachedHomeExploreAlbums,
        heavy: _cachedHomeHeavyRotationAlbums,
      );
    }

    // One raw pass over the albums, then a resolve for the rows that show.
    final raw = _rawBrainAlbums();
    final recent = _recentBrainAlbums(raw, limit: 14);
    final played = _lastPlayedAlbums(raw, limit: 10);
    final primaryAlbums = played.isNotEmpty ? played : recent;
    final allAlbums = _albums;
    final library = allAlbums
        .where((a) => !primaryAlbums.contains(a))
        .take(14)
        .map(_resolvedAlbumMap)
        .toList();
    final explore = (_shuffledExploreAlbums.isEmpty
            ? (List<Map<String, String>>.from(allAlbums)..shuffle())
                .take(14)
                .toList()
            : _shuffledExploreAlbums)
        .map(_resolvedAlbumMap)
        .toList();
    final heavy = primaryAlbums.take(8).toList();

    // Debug: Check first album metadata
    if (kHomeCacheDebug && recent.isNotEmpty) {
      final first = recent.first;
      debugPrint(
          '[HomeCache] First recent album: displayName="${first['displayName']}" artist="${first['artist']}" name="${first['name']}"');
    }

    if (kHomeCacheDebug) {
      debugPrint(
          '[HomeCache] Cache rebuilt: recent=${recent.length}, played=${played.length}, library=${library.length}, explore=${explore.length}, heavy=${heavy.length}');
    }

    _cachedHomeListKey = cacheKey;
    _cachedRecentBrainAlbums = recent;
    _cachedLastPlayedAlbums = played;
    _cachedHomeLibraryAlbums = library;
    _cachedHomeExploreAlbums = explore;
    _cachedHomeHeavyRotationAlbums = heavy;

    return (
      recent: recent,
      played: played,
      library: library,
      explore: explore,
      heavy: heavy,
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    if (hour < 21) return 'Good evening';
    return 'Good night';
  }

  Widget buildHomeTab() {
    final stopwatch = Stopwatch()..start();
    final colors = _safeColors(_currentDynamicColors);
    final homeData = _cachedHomeTabData();
    final played = homeData.played;
    // Searching filters the existing rows in place. The page never swaps to a
    // separate results list, so the field keeps its text and focus and the
    // layout does not jump between keystrokes.
    final searchQuery = _homeSearchQuery.trim().toLowerCase();
    final searchActive = searchQuery.isNotEmpty;
    bool matchesSearch(Map<String, String> album) {
      if (!searchActive) return true;
      return _libraryAlbumTitle(album)
              .toLowerCase()
              .contains(searchQuery) ||
          _libraryAlbumArtist(album).toLowerCase().contains(searchQuery);
    }

    final recentRow = searchActive
        ? homeData.recent.where(matchesSearch).toList()
        : homeData.recent;
    final playedRow = searchActive
        ? played.where(matchesSearch).toList()
        : played;
    final libraryRow = searchActive
        ? homeData.library.where(matchesSearch).toList()
        : homeData.library;
    final exploreRow = searchActive
        ? homeData.explore.where(matchesSearch).toList()
        : homeData.explore;
    final heavyRow = searchActive
        ? homeData.heavy.where(matchesSearch).toList()
        : homeData.heavy;
    final noSearchResults = searchActive &&
        recentRow.isEmpty &&
        playedRow.isEmpty &&
        libraryRow.isEmpty &&
        exploreRow.isEmpty &&
        heavyRow.isEmpty;
    final primaryAlbums = playedRow.isNotEmpty
        ? playedRow
        : (recentRow.isNotEmpty ? recentRow : const <Map<String, String>>[]);
    final allAlbums = _albums;

    final glowColor = _isDarkMode ? Colors.white : _neonMagenta;

    final page = RepaintBoundary(
        child: NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        return false;
      },
      child: Container(
        color: Colors.transparent,
        child: RefreshIndicator(
          onRefresh: () async {
            HapticFeedback.mediumImpact();
            await Future.delayed(const Duration(milliseconds: 500));
          },
          color: glowColor,
          backgroundColor: Colors.transparent,
          displacement: 60,
          child: CustomScrollView(
              key: const PageStorageKey('home_tab_v3'),
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 60, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _HomeGreetingHeader(
                      greeting: _greeting(),
                      colors: colors,
                      onSearch: () =>
                          setState(() => _homeSearchOpen = true),
                      onSources: _openSourceChoiceSheetFromPart,
                      onSettings: _openSettingsSheet,
                      isDarkMode: _isDarkMode,
                      searchOpen: _homeSearchOpen,
                      searchController: _homeSearchController,
                      onSearchChanged: (value) =>
                          setState(() => _homeSearchQuery = value),
                      onCloseSearch: () => setState(() {
                        _homeSearchOpen = false;
                        _homeSearchQuery = '';
                        _homeSearchController.clear();
                      }),
                    ),
                  ),
                ),
                if (noSearchResults)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'No albums match "$_homeSearchQuery"',
                        style: _interStyle(
                          color: glowColor.withOpacity(0.75),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (_loadingMetadata)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: _HomeProgressBlock(
                        label: _metadataStatusLabel(),
                        progress: _metadataTotal > 0
                            ? (_metadataDone / _metadataTotal).clamp(0.0, 1.0)
                            : null,
                        colors: colors,
                        onTap: _openSettingsSheet,
                      ),
                    ),
                  ),
                if (_loadingSaved || _isScanning)
                  const SliverFillRemaining(
                    child: Center(child: _HomeLoader()),
                  )
                else if (_albums.isEmpty)
                  SliverFillRemaining(
                    child: _HomeEmptyState(
                        onSources: _openSourceChoiceSheetFromPart),
                  )
                else ...[
                  // Recently Played row
                  if (_homeShowContinue && primaryAlbums.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Recently Played',
                          style: _interStyle(
                            color: glowColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _AnimatedSection(
                          delay: 120,
                          child: _HomeAlbumRow(
                            albums: primaryAlbums,
                            onTap: _openAlbumByBrain,
                            isDarkMode: _isDarkMode,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Your Library row
                  if (_homeShowArtists && libraryRow.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Your Library',
                          style: _interStyle(
                            color: glowColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _AnimatedSection(
                          delay: 220,
                          child: _HomeAlbumRow(
                            albums: libraryRow,
                            onTap: _openAlbumByBrain,
                            isDarkMode: _isDarkMode,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Explore row (all albums shuffled)
                  if (_homeShowDiscovery &&
                      allAlbums.length > 4 &&
                      exploreRow.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Explore',
                          style: _interStyle(
                            color: glowColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _AnimatedSection(
                          delay: 320,
                          child: _HomeAlbumRow(
                            albums: exploreRow,
                            onTap: _openAlbumByBrain,
                            isDarkMode: _isDarkMode,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Heavy Rotation
                  if (_homeShowDiscovery && heavyRow.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Heavy Rotation',
                          style: _interStyle(
                            color: glowColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _AnimatedSection(
                          delay: 420,
                          child: _HomeAlbumRow(
                            albums: heavyRow,
                            onTap: _openAlbumByBrain,
                            isDarkMode: _isDarkMode,
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 170),
                    ),
                  ],
                ],
              ]),
        ),
      ),
    ));
    assert(() {
      _verboseUiLog('Home build: ${stopwatch.elapsedMicroseconds}us');
      return true;
    }());
    return page;
  }
}

// ─── Elevated Home Widgets ───────────────────────────────────────────────────

class _HomeGreetingHeader extends StatelessWidget {
  final String greeting;
  final List<Color> colors;
  final VoidCallback onSearch;
  final VoidCallback onSources;
  final VoidCallback onSettings;
  final bool isDarkMode;
  final bool searchOpen;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onCloseSearch;
  final TextEditingController searchController;

  const _HomeGreetingHeader({
    required this.greeting,
    required this.colors,
    required this.onSearch,
    required this.onSources,
    required this.onSettings,
    required this.isDarkMode,
    required this.searchOpen,
    required this.onSearchChanged,
    required this.onCloseSearch,
    required this.searchController,
  });

  @override
  Widget build(BuildContext context) {
    final glowColor = isDarkMode ? Colors.white : _neonMagenta;

    // The greeting always stays put. Search only adds a field under it, so
    // nothing on the page jumps or disappears when the icon is tapped.
    final headerRow = Row(
      children: [
        Expanded(
          child: Text(
            greeting,
            style: _interStyle(
              color: glowColor,
              fontSize: 36,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (searchOpen)
          IconButton(
            onPressed: onCloseSearch,
            icon: Icon(Icons.close_rounded,
                color: glowColor.withOpacity(0.88), size: 24),
          )
        else ...[
          IconButton(
            onPressed: onSearch,
            icon: Icon(Icons.search_rounded,
                color: glowColor.withOpacity(0.88), size: 26),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onSources,
            icon: Icon(Icons.storage_rounded,
                color: glowColor.withOpacity(0.88), size: 26),
          ),
          const SizedBox(width: 2),
          IconButton(
            onPressed: onSettings,
            icon: Icon(Icons.tune_rounded,
                color: glowColor.withOpacity(0.88), size: 24),
          ),
        ],
      ],
    );

    if (!searchOpen) return headerRow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headerRow,
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isDarkMode
                ? Colors.white.withOpacity(0.07)
                : Colors.black.withOpacity(0.03),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.14)
                  : Colors.black.withOpacity(0.10),
            ),
          ),
          child: TextField(
            controller: searchController,
            autofocus: true,
            onChanged: onSearchChanged,
            textInputAction: TextInputAction.search,
            style: _interStyle(
              color: isDarkMode ? _textPri : const Color(0xFF151119),
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              icon: Icon(Icons.search_rounded, color: colors[1], size: 22),
              hintText: 'Search albums and artists',
              hintStyle: _interStyle(
                color: isDarkMode ? _textSub : const Color(0xFF5F5A68),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeProgressBlock extends StatelessWidget {
  final String label;
  final double? progress;
  final List<Color> colors;
  final VoidCallback onTap;

  const _HomeProgressBlock({
    required this.label,
    required this.progress,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(colors);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF121214),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: safe[1],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: _interStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: Colors.white.withOpacity(0.1),
                  valueColor: AlwaysStoppedAnimation<Color>(safe[1]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HomeLoader extends StatelessWidget {
  const _HomeLoader();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            valueColor:
                AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.6)),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Loading...',
          style: _interStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _HomeEmptyState extends StatelessWidget {
  final VoidCallback onSources;

  const _HomeEmptyState({required this.onSources});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.music_note_rounded,
              size: 64,
              color: Colors.white.withOpacity(0.3),
            ),
            const SizedBox(height: 24),
            Text(
              'No music yet',
              style: _interStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Choose Google Drive or import local files to start',
              textAlign: TextAlign.center,
              style: _interStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: onSources,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Choose source',
                style: _interStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeroAlbum extends StatefulWidget {
  final Map<String, String> hero;
  final List<Color> colors;
  final VoidCallback onTap;

  const _HomeHeroAlbum({
    required this.hero,
    required this.colors,
    required this.onTap,
  });

  @override
  State<_HomeHeroAlbum> createState() => _HomeHeroAlbumState();
}

class _HomeHeroAlbumState extends State<_HomeHeroAlbum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.hero['displayName'] ?? widget.hero['name'] ?? 'Unknown';
    final artist = widget.hero['artist'] ?? 'Unknown Artist';
    final cover = widget.hero['cover'] ?? widget.hero['coverUrl'] ?? '';
    final gradient = getAlbumGradient(name);
    final safe = _safeColors(widget.colors);

    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onTap();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        height: 320,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kArtworkRadius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
          boxShadow: [
            BoxShadow(
              color: safe[1].withOpacity(0.4),
              blurRadius: 50,
              offset: const Offset(0, 25),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover.isNotEmpty)
              _coverImage(
                cover,
                fit: BoxFit.cover,
                cacheSize: _coverTileDecodeSize,
                errorBuilder: (_, __, ___) => _AlbumFallbackCover(
                  name: name,
                  colors: gradient,
                  radius: 0,
                  small: false,
                ),
              )
            else
              _AlbumFallbackCover(
                name: name,
                colors: gradient,
                radius: 0,
                small: false,
              ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.75),
                  ],
                ),
              ),
            ),
            Center(
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: 1.0 + (_pulseController.value * 0.05),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Icon(Icons.play_arrow_rounded,
                          color: Colors.black, size: 36),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _interStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _interStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedSection extends StatefulWidget {
  final Widget child;
  final int delay;

  const _AnimatedSection({
    required this.child,
    required this.delay,
  });

  @override
  State<_AnimatedSection> createState() => _AnimatedSectionState();
}

class _AnimatedSectionState extends State<_AnimatedSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
            .animate(_animation),
        child: widget.child,
      ),
    );
  }
}

class _HomeAlbumRow extends StatelessWidget {
  final List<Map<String, String>> albums;
  final ValueChanged<Map<String, String>> onTap;
  final bool isDarkMode;

  const _HomeAlbumRow({
    required this.albums,
    required this.onTap,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 192,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        itemBuilder: (context, index) {
          final album = albums[index];
          return Padding(
            padding:
                EdgeInsets.only(right: index == albums.length - 1 ? 0 : 12),
            child: FadeSlideIn(
              key: ValueKey('home-row-${album['id'] ?? album['name']}'),
              child: _HomeAlbumCard(
                key: ValueKey(album['id'] ?? album['name']),
                info: album,
                onTap: () => onTap(album),
                isDarkMode: isDarkMode,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _JumpBackInSection extends StatelessWidget {
  final List<Map<String, String>> history;
  final List<Color> colors;
  final ValueChanged<Map<String, String>> onTap;

  const _JumpBackInSection({
    required this.history,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jump back in',
          style: _interStyle(
            color: _neonMagenta,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: history.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _JumpBackInCard(
              item: history[i],
              onTap: () => onTap(history[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _JumpBackInCard extends StatelessWidget {
  final Map<String, String> item;
  final VoidCallback onTap;

  const _JumpBackInCard({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = item['title'] ?? 'Track';
    final cover = item['cover'] ?? '';
    final gradient = getAlbumGradient(title);

    return FadeSlideIn(
      key: ValueKey('jump-${item['title'] ?? 'track'}'),
      child: PressableScale(
        onTap: onTap,
        child: SizedBox(
          width: 140,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Container(
                    width: 140,
                    height: 100,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(kArtworkRadius),
                      gradient: LinearGradient(colors: gradient),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: cover.isNotEmpty
                        ? _coverImage(
                            cover,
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
                            small: true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _interStyle(
                  color: _neonMagenta,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingShuffleButton extends StatefulWidget {
  final List<Color> colors;
  final VoidCallback onTap;

  const _FloatingShuffleButton({
    required this.colors,
    required this.onTap,
  });

  @override
  State<_FloatingShuffleButton> createState() => _FloatingShuffleButtonState();
}

class _FloatingShuffleButtonState extends State<_FloatingShuffleButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(widget.colors);

    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: safe[1],
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: safe[1].withOpacity(0.4),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Icon(Icons.shuffle_rounded, color: Colors.black, size: 28),
        ),
      ),
    );
  }
}

class _HomeAlbumTile extends StatefulWidget {
  final Map<String, String> album;
  final String heroTag;
  final VoidCallback onTap;

  const _HomeAlbumTile({
    required this.album,
    required this.heroTag,
    required this.onTap,
  });

  @override
  State<_HomeAlbumTile> createState() => _HomeAlbumTileState();
}

class _HomeAlbumTileState extends State<_HomeAlbumTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name =
        widget.album['displayName'] ?? widget.album['name'] ?? 'Unknown';
    final artist = widget.album['artist'] ?? 'Unknown Artist';
    final cover = widget.album['cover'] ?? widget.album['coverUrl'] ?? '';
    final gradient = getAlbumGradient(name);

    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: SizedBox(
          width: 140,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: widget.heroTag,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(kArtworkRadius),
                    gradient: LinearGradient(colors: gradient),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: cover.isNotEmpty
                      ? _coverImage(
                          cover,
                          fit: BoxFit.cover,
                          cacheSize: _coverTileDecodeSize,
                          errorBuilder: (_, __, ___) => _AlbumFallbackCover(
                            name: name,
                            colors: gradient,
                            radius: kArtworkRadius,
                            small: true,
                          ),
                        )
                      : _AlbumFallbackCover(
                          name: name,
                          colors: gradient,
                          radius: kArtworkRadius,
                          small: true,
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _interStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _interStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
