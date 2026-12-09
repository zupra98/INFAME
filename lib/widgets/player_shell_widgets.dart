part of '../main.dart';

class MusixApp extends StatelessWidget {
  const MusixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Infame',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        sliderTheme: const SliderThemeData(
          thumbColor: _accentDefault,
          activeTrackColor: _pink,
          inactiveTrackColor: _glassWhite,
          trackHeight: 4,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final WidgetBuilder builder;

  const _KeepAlivePage({super.key, required this.builder});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.builder(context);
  }
}

extension _PlayerShellWidgetsExtension on _MainScreenState {
  Widget _buildMainShellFromPart() {
    if (_user == null && !_hasLocalMusicLibrary) {
      return _buildSignInScreen();
    }

    final bgColor = _isDarkMode ? _darkBg : _lightBg;
    final safeBottom = MediaQuery.of(context).padding.bottom;

    final shell = Scaffold(
      backgroundColor: bgColor,
      extendBody: false,
      // Keyboard insets belong to the sheets that own text fields. Resizing
      // the shell pushed the mini player and the nav pills up instead.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: _NeonBlobBackground(
              isDarkMode: _isDarkMode,
              palette: _artBackdropPalette,
            ),
          ),
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                // The feed stays mounted behind the album page. It used to be
                // swapped out, so coming back rebuilt it and replayed every
                // entrance animation, which read as a cheap fade.
                Positioned.fill(child: _shellPagerForShell()),
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: _viewingAlbum == null,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 380),
                      reverseDuration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        fit: StackFit.expand,
                        children: [
                          ...previousChildren,
                          if (currentChild != null) currentChild,
                        ],
                      ),
                      transitionBuilder: _albumPageTransition,
                      child: _viewingAlbum == null
                          ? const SizedBox.shrink(key: ValueKey('album-none'))
                          : DecoratedBox(
                              key: const ValueKey('album-page'),
                              decoration: BoxDecoration(color: bgColor),
                              child: Stack(
                                children: [
                                  // The same background widget as the shell,
                                  // shifted to screen coordinates so the blobs
                                  // line up exactly with Home. The page sits
                                  // inside the SafeArea, so without the offset
                                  // the status-bar strip and the page showed
                                  // two different colours with a seam between.
                                  Positioned.fill(
                                    child: Transform.translate(
                                      offset: Offset(
                                          0, -MediaQuery.of(context).padding.top),
                                      child: OverflowBox(
                                        alignment: Alignment.topCenter,
                                        minHeight: 0,
                                        maxHeight: double.infinity,
                                        child: SizedBox(
                                          width: MediaQuery.of(context)
                                              .size
                                              .width,
                                          height: MediaQuery.of(context)
                                              .size
                                              .height,
                                          // The page paints its own album, so
                                          // a page that is not the playing one
                                          // still looks like itself.
                                          child: _NeonBlobBackground(
                                            isDarkMode: _isDarkMode,
                                            palette: _viewedAlbumPalette ??
                                                _artBackdropPalette,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(child: _buildAlbumView()),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 18 + safeBottom,
            left: 14,
            right: 14,
            child: SafeArea(
              top: false,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                  child: Container(
                    height: 64,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _isDarkMode
                          ? (_darkBg).withOpacity(0.45)
                          : _lightGlassBase.withOpacity(0.86),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: _paletteGlowPrimary.withOpacity(0.25),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _paletteGlowPrimary.withOpacity(0.15),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: _NavBarItem(
                            icon: Icons.home_rounded,
                            label: 'Home',
                            isDarkMode: _isDarkMode,
                            isSelected: _navIndex == 0,
                            accent: _albumAccent(
                                _currentDynamicColors, _isDarkMode),
                            onTap: () => _selectRootTab(0),
                          ),
                        ),
                        Expanded(
                          child: _NavBarItem(
                            icon: Icons.library_music_rounded,
                            label: 'Library',
                            isDarkMode: _isDarkMode,
                            isSelected: _navIndex == 1,
                            accent: _albumAccent(
                                _currentDynamicColors, _isDarkMode),
                            onTap: () => _selectRootTab(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: _nowPlaying,
            builder: (context, _) {
              final hasCurrentTrack = _nowPlaying.hasCurrentTrack;
              final shouldShowMiniPlayer = hasCurrentTrack;
              if (!shouldShowMiniPlayer) {
                return const SizedBox.shrink();
              }
              return Positioned(
                bottom: 88 + safeBottom,
                left: 16,
                right: 16,
                child: FadeSlideIn(
                  // One stable key: the bar must stay on screen and swap its
                  // contents, not remount (which replayed the entrance).
                  key: const ValueKey('mini-player'),
                  child: _PlayerFloatingBar(
                    player: _player,
                    onNext: () => _playNext(),
                    onPrev: () => _playPrev(),
                    onOpenNowPlaying: _openNowPlayingPage,
                    resolveMiniPlayerTrack: _resolveMiniPlayerTrack,
                    onPlayFromQueue: (track, index) => _playQueueIndex(index),
                    isDarkMode: _isDarkMode,
                    knownTrackDurationsMs: _knownTrackDurationsMs,
                    knownTrackDurations: _knownTrackDurations,
                  ),
                ),
              );
            },
          ),
          ValueListenableBuilder<String?>(
            valueListenable: _localImportStatus,
            builder: (context, status, _) {
              final message = status?.trim() ?? '';
              if (message.isEmpty) return const SizedBox.shrink();
              return Positioned(
                top: 18,
                left: 18,
                right: 18,
                child: IgnorePointer(
                  child: GlassyContainer(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    customBorder:
                        (_isDarkMode ? _accentDefault : _lightAccentPink)
                            .withOpacity(0.22),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: _pink,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            message,
                            style: _interStyle(
                              color: _isDarkMode ? _textPri : _lightText,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );

    // Inside an album, back returns to the feed instead of leaving the app.
    // The album page is a body swap rather than a route, so the system back
    // used to pop the root route and exit.
    return PopScope(
      canPop: _viewingAlbum == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_viewingAlbum != null) _closeAlbum();
      },
      child: shell,
    );
  }

  /// The feed while an album is open: frozen.
  ///
  /// Every play tap rebuilds the shell, and re-building the library behind the
  /// album page (113 albums, shelves, artist index) cost a measured 246 ms
  /// frame. Returning the same widget instance makes Flutter skip that subtree
  /// entirely; when the album closes it is rebuilt once, in place, so scroll
  /// position and entrance-animation state survive.
  Widget _shellPagerForShell() {
    if (_viewingAlbum == null) {
      _frozenPager = null;
      return _buildShellPager();
    }
    return _frozenPager ??= _buildShellPager();
  }

  Widget _buildShellPager() {
    return PageView.builder(
      controller: _pageController,
      physics: const BouncingScrollPhysics(),
      itemCount: 2,
      onPageChanged: (index) {
        debugPrint('PageView onPageChanged index=$index');
        _mainShellSetState(() {
          _navIndex = index;
          _viewingAlbum = null;
          // The palette belongs to what is playing, not to the page you are
          // looking at. Resetting it here is what turned Home pink again
          // while a yellow album played.
        });
      },
      itemBuilder: (context, index) {
        switch (index) {
          case 0:
            return _KeepAlivePage(
              key: const PageStorageKey('home_keep_alive'),
              builder: (_) => buildHomeTab(),
            );
          case 1:
            return _KeepAlivePage(
              key: const PageStorageKey('library_keep_alive'),
              builder: (_) => buildLibraryTab(),
            );
          default:
            return const SizedBox.shrink();
        }
      },
    );
  }

  /// Album pages rise over the feed: a short slide, a hair of scale and a fade
  /// on one ease-out curve, reversed on the way back.
  Widget _albumPageTransition(Widget child, Animation<double> animation) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutQuint,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.055),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.982, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }

  Widget _buildSignInScreenFromPart() {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: _buildAppBackground(
              [_pink, _accentDefault, _purple, _cyan],
              signIn: true,
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: _buildSourceChoiceContent(
                  compact: false,
                  onDrive: _signIn,
                  onLocal: _showLocalImportChooser,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSourceChoiceSheetFromPart() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.72),
      builder: (sheetContext) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: Container(
            margin: const EdgeInsets.only(top: 110),
            decoration: BoxDecoration(
              color: (_isDarkMode ? _darkBg : _lightBg).withOpacity(0.98),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(30)),
              border: Border(
                top: BorderSide(
                  color: (_isDarkMode ? Colors.white : Colors.black)
                      .withOpacity(0.08),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                child: _buildSourceChoiceContent(
                  compact: true,
                  onDrive: () {
                    Navigator.pop(sheetContext);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _signIn();
                    });
                  },
                  onLocal: () {
                    Navigator.pop(sheetContext);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _showLocalImportChooser();
                    });
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSourceChoiceContent({
    required bool compact,
    required VoidCallback onDrive,
    required VoidCallback onLocal,
  }) {
    final accent = _isDarkMode ? _accentDefault : _lightAccentPink;
    final subTextColor = _isDarkMode ? _textSub : _lightSubtext;
    final titleSize = compact ? 30.0 : 44.0;
    final spacing = compact ? 2.5 : 4.0;

    Widget buildChoiceCard({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return PressableScale(
        onTap: onTap,
        child: GlassyContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          customBorder: accent.withOpacity(0.28),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      accent.withOpacity(0.34),
                      accent.withOpacity(0.12),
                    ],
                  ),
                ),
                child: Icon(icon, color: accent, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: _interStyle(
                        color: _isDarkMode ? _textPri : _lightText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: _interStyle(
                        color: subTextColor,
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGradientText('INFAME', size: titleSize, spacing: spacing),
        const SizedBox(height: 12),
        Text(
          'Choose where your music comes from.',
          textAlign: TextAlign.center,
          style: _interStyle(
            color: subTextColor,
            fontSize: compact ? 13 : 14,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 22),
        buildChoiceCard(
          icon: Icons.cloud_rounded,
          title: 'Use Google Drive',
          subtitle: 'Sign in and browse your Drive library.',
          onTap: onDrive,
        ),
        const SizedBox(height: 14),
        buildChoiceCard(
          icon: Icons.folder_open_rounded,
          title: 'Use Local Files',
          subtitle: 'Import files or scan a music folder without signing in.',
          onTap: onLocal,
        ),
        const SizedBox(height: 18),
        ValueListenableBuilder<String?>(
          valueListenable: _localImportStatus,
          builder: (context, status, _) {
            final message = status?.trim() ?? '';
            if (message.isNotEmpty) {
              return GlassyContainer(
                radius: 18,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                customBorder: accent.withOpacity(0.18),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: _pink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        message,
                        style: _interStyle(
                          color: _isDarkMode ? _textPri : _lightText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return _signingIn
                ? const Center(child: CircularProgressIndicator(color: _pink))
                : Text(
                    _user == null
                        ? 'Google login is only needed for Drive.'
                        : 'Drive is connected. Local files still work too.',
                    textAlign: TextAlign.center,
                    style: _interStyle(
                      color: subTextColor.withOpacity(0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  );
          },
        ),
      ],
    );
  }

  Widget _buildNowPlayingTabFromPart() {
    return ListenableBuilder(
      listenable: _nowPlaying,
      builder: (context, _) {
        final track = _nowPlaying.track;
        if (track == null) {
          final textColor = _isDarkMode ? _darkTextPri : _lightTextPri;
          final subTextColor = _isDarkMode ? _darkTextSub : _lightTextSub;
          final accent = _paletteGlowPrimary;
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.music_off_rounded, size: 52, color: accent),
                  const SizedBox(height: 16),
                  Text(
                    'Nothing playing',
                    textAlign: TextAlign.center,
                    style: _interStyle(
                      color: textColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pick something from Home or Library',
                    textAlign: TextAlign.center,
                    style: _interStyle(
                      color: subTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final trackId = DriveUtils.effectiveId(track) ?? '';
        final record = trackId.isEmpty ? null : _libraryTrackIndex[trackId];
        // The record's stored name can be a stale or technical folder label
        // ("cache"), so prefer the album's resolved title, which already
        // honours a metadata override.
        final albumRecord = _albumById(record?['albumId'] ?? '');
        final resolvedAlbumName =
            albumRecord == null ? '' : _resolvedAlbumTitle(albumRecord).trim();
        final albumName = resolvedAlbumName.isNotEmpty
            ? resolvedAlbumName
            : ((record?['album'] ?? record?['albumName'] ?? '')).trim();

        return _FullScreenPlayerSheet(
          player: _player,
          onNext: () => _playNext(),
          onPrev: () => _playPrev(),
          onPlayFromQueue: (queueTrack, index) => _playQueueIndex(index),
          onRemoveQueueItemAt: _removeQueueItemAt,
          onClearUpcomingQueue: _clearUpcomingQueue,
          isDarkMode: _isDarkMode,
          backdropPalette: _artBackdropPalette,
          albumName: albumName,
          coverForTrack: _queueCoverForTrack,
          isLiked: _isTrackLiked(track),
          onToggleLiked: () => _toggleLikedTrack(track),
          knownTrackDurationsMs: _knownTrackDurationsMs,
          knownTrackDurations: _knownTrackDurations,
          embedded: true,
        );
      },
    );
  }
}
