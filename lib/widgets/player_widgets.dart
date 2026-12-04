part of '../main.dart';

// ─── Vinyl Disc ─────────────────────────────────────────────────────────────
class _VinylDisc extends StatelessWidget {
  final double size;
  final String? coverUrl;
  final List<Color> colors;
  final bool showGrooves;

  const _VinylDisc({
    required this.size,
    required this.coverUrl,
    required this.colors,
    this.showGrooves = true,
  });

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(colors);
    final centerSize = size * 0.22;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Main vinyl disc with realistic gradient
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: Alignment(-0.3, -0.3),
                radius: 1.2,
                colors: [
                  const Color(0xFF232323),
                  const Color(0xFF111111),
                  const Color(0xFF080808),
                  const Color(0xFF040404),
                ],
                stops: const [0.0, 0.3, 0.7, 1.0],
              ),
              // A hairline rim keeps the disc's silhouette readable against a
              // dark backdrop; without it only the grooves showed and the
              // record read as a faint ring.
              border: Border.all(
                color: Colors.white.withOpacity(0.16),
                width: 0.8,
              ),
              boxShadow: [
                // Kept tight. A wide, bright accent glow read as a second pale
                // disc sitting behind the record instead of a shadow.
                BoxShadow(
                  color: safe[0].withOpacity(0.24),
                  blurRadius: size * 0.12,
                  spreadRadius: size * 0.006,
                  offset: Offset(0, size * 0.04),
                ),
              ],
            ),
          ),
          // Angled glare/reflection
          Positioned.fill(
            child: ClipOval(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withOpacity(0.0),
                      Colors.white.withOpacity(0.0),
                      Colors.white.withOpacity(0.02),
                      Colors.white.withOpacity(0.16),
                      Colors.white.withOpacity(0.0),
                    ],
                    stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
                    transform: const GradientRotation(0.5),
                  ),
                ),
              ),
            ),
          ),
          if (showGrooves) ...[
            // Grooves were at 0.03–0.04 and vanished on the near-black disc,
            // leaving the exposed crescent looking like a hollow ring.
            _VinylRing(size: size * 0.92, opacity: 0.10),
            _VinylRing(size: size * 0.84, opacity: 0.13),
            _VinylRing(size: size * 0.78, opacity: 0.09),
            _VinylRing(size: size * 0.72, opacity: 0.13),
            _VinylRing(size: size * 0.66, opacity: 0.09),
            _VinylRing(size: size * 0.60, opacity: 0.13),
            _VinylRing(size: size * 0.54, opacity: 0.09),
            _VinylRing(size: size * 0.48, opacity: 0.13),
            _VinylRing(size: size * 0.42, opacity: 0.10),
          ],
          // Center label with album artwork
          Container(
              width: centerSize,
              height: centerSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: safe,
                ),
                border: Border.all(
                    color: Colors.white.withOpacity(0.08), width: 0.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: (() {
                final provider = coverUrl != null && coverUrl!.isNotEmpty
                    ? _coverProvider(coverUrl!)
                    : null;
                if (provider != null) {
                  return Image(
                    image: provider,
                    fit: BoxFit.cover,
                    width: centerSize,
                    height: centerSize,
                  );
                }
                return Icon(
                  Icons.music_note_rounded,
                  size: size * 0.18,
                  color: Colors.white.withOpacity(0.50),
                );
              })()),
        ],
      ),
    );
  }
}

class _NowPlayingMarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double height;
  final double pixelsPerSecond;
  final Duration pauseStart;
  final Duration pauseEnd;
  final TextAlign textAlign;

  const _NowPlayingMarqueeText({
    required this.text,
    required this.style,
    required this.height,
    this.pixelsPerSecond = 32,
    this.pauseStart = const Duration(milliseconds: 900),
    this.pauseEnd = const Duration(milliseconds: 900),
    this.textAlign = TextAlign.left,
  });

  @override
  State<_NowPlayingMarqueeText> createState() => _NowPlayingMarqueeTextState();
}

class _NowPlayingMarqueeTextState extends State<_NowPlayingMarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _availableWidth = 0;
  double _textWidth = 0;
  bool _scrolling = false;
  bool _measureScheduled = false;
  String _lastText = '';
  TextStyle? _lastStyle;
  TextDirection? _lastDirection;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant _NowPlayingMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.style != widget.style ||
        oldWidget.height != widget.height ||
        oldWidget.pixelsPerSecond != widget.pixelsPerSecond ||
        oldWidget.pauseStart != widget.pauseStart ||
        oldWidget.pauseEnd != widget.pauseEnd) {
      _resetScroll();
      _scheduleMeasure(force: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _resetScroll() {
    _controller.stop();
    _controller.value = 0;
    _scrolling = false;
  }

  void _scheduleMeasure({bool force = false}) {
    if (_measureScheduled && !force) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      _measure();
    });
  }

  void _measure() {
    final direction = Directionality.of(context);
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textDirection: direction,
      maxLines: 1,
      ellipsis: null,
    )..layout();

    final availableWidth = _availableWidth;
    final textWidth = painter.width;
    final shouldScroll = textWidth > availableWidth + 1;

    final changed = _textWidth != textWidth ||
        _availableWidth != availableWidth ||
        _scrolling != shouldScroll ||
        _lastText != widget.text ||
        _lastStyle != widget.style ||
        _lastDirection != direction;

    if (!changed) return;

    setState(() {
      _textWidth = textWidth;
      _availableWidth = availableWidth;
      _scrolling = shouldScroll;
      _lastText = widget.text;
      _lastStyle = widget.style;
      _lastDirection = direction;
    });

    if (_scrolling) {
      final overflow = math.max(0.0, _textWidth - _availableWidth);
      final scrollMs =
          math.max(4000, ((overflow / widget.pixelsPerSecond) * 1000).round());
      _controller.duration = Duration(
        milliseconds: widget.pauseStart.inMilliseconds +
            scrollMs +
            widget.pauseEnd.inMilliseconds +
            scrollMs,
      );
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _resetScroll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (_availableWidth != availableWidth || _lastText != widget.text) {
          _availableWidth = availableWidth;
          _scheduleMeasure();
        }

        final textWidget = Text(
          widget.text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textAlign: widget.textAlign,
          style: widget.style,
        );

        if (!_scrolling || _textWidth <= _availableWidth + 1) {
          return Align(
            alignment: widget.textAlign == TextAlign.center
                ? Alignment.center
                : Alignment.centerLeft,
            child: SizedBox(
              width: availableWidth,
              height: widget.height,
              child: textWidget,
            ),
          );
        }

        final overflow = math.max(0.0, _textWidth - _availableWidth);
        final pauseStartMs = widget.pauseStart.inMilliseconds;
        final pauseEndMs = widget.pauseEnd.inMilliseconds;
        final scrollMs =
            math.max(1, ((overflow / widget.pixelsPerSecond) * 1000).round());
        final scrollBackMs = scrollMs;

        return ClipRect(
          child: SizedBox(
            width: availableWidth,
            height: widget.height,
            child: AnimatedBuilder(
              animation: _controller,
              child: SizedBox(
                width: _textWidth,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: textWidget,
                ),
              ),
              builder: (context, child) {
                final totalMs = _controller.duration?.inMilliseconds ??
                    (pauseStartMs + scrollMs + pauseEndMs + scrollBackMs);
                final elapsedMs = (_controller.value * totalMs)
                    .clamp(0.0, totalMs.toDouble());
                double offset = 0;
                if (elapsedMs <= pauseStartMs) {
                  offset = 0;
                } else if (elapsedMs <= pauseStartMs + scrollMs) {
                  final local = (elapsedMs - pauseStartMs) / scrollMs;
                  offset = -overflow *
                      Curves.easeInOutCubic.transform(
                        local.clamp(0.0, 1.0),
                      );
                } else if (elapsedMs <= pauseStartMs + scrollMs + pauseEndMs) {
                  offset = -overflow;
                } else {
                  final local =
                      (elapsedMs - pauseStartMs - scrollMs - pauseEndMs) /
                          scrollBackMs;
                  offset = -overflow +
                      overflow *
                          Curves.easeInOutCubic.transform(
                            local.clamp(0.0, 1.0),
                          );
                }

                return Transform.translate(
                  offset: Offset(offset, 0),
                  child: child,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _NowPlayingMetaBlock extends StatelessWidget {
  final Map<String, String> meta;
  final bool isDarkMode;
  final bool compact;

  const _NowPlayingMetaBlock({
    required this.meta,
    required this.isDarkMode,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final title = (meta['title'] ?? 'Unknown').trim();
    final artist = (meta['artist'] ?? 'Unknown Artist').trim();
    final album = (meta['album'] ?? '').trim();

    final titleStyle = _interStyle(
      fontSize: compact ? 20 : 22,
      height: 1.06,
      fontWeight: FontWeight.w900,
      color: isDarkMode ? Colors.white.withOpacity(0.95) : _lightText,
      letterSpacing: -0.75,
    );
    final artistStyle = _interStyle(
      fontSize: compact ? 13 : 14,
      height: 1.08,
      fontWeight: FontWeight.w600,
      color: isDarkMode ? Colors.white.withOpacity(0.60) : _lightSubtext,
      letterSpacing: -0.12,
    );
    final albumStyle = _interStyle(
      fontSize: compact ? 11.5 : 12,
      height: 1.06,
      fontWeight: FontWeight.w700,
      color: isDarkMode
          ? Colors.white.withOpacity(0.42)
          : _lightSubtext.withOpacity(0.92),
      letterSpacing: -0.05,
    );

    return SizedBox(
      height: compact ? 66 : 72,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: compact ? 23 : 25,
            child: _NowPlayingMarqueeText(
              text: title,
              style: titleStyle,
              height: compact ? 23 : 25,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: compact ? 16 : 17,
            child: _NowPlayingMarqueeText(
              text: artist,
              style: artistStyle,
              height: compact ? 16 : 17,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: compact ? 14 : 15,
            child: _NowPlayingMarqueeText(
              text: album.isEmpty ? ' ' : album,
              style: albumStyle,
              height: compact ? 14 : 15,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _VinylRing extends StatelessWidget {
  final double size;
  final double opacity;

  const _VinylRing({
    required this.size,
    this.opacity = 0.055,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(opacity), width: 1),
      ),
    );
  }
}

// ─── Interactive Cover Art with Vinyl Animation ───────────────────────────────
class _InteractiveCoverArt extends StatefulWidget {
  final String? heroTag;
  final String? coverUrl;
  final List<Color> colors;
  final double size;
  final bool shadow;
  final bool isPlaying;

  const _InteractiveCoverArt({
    super.key,
    this.heroTag,
    required this.coverUrl,
    required this.colors,
    required this.size,
    this.shadow = true,
    this.isPlaying = false,
  });

  @override
  State<_InteractiveCoverArt> createState() => _InteractiveCoverArtState();
}

class _InteractiveCoverArtState extends State<_InteractiveCoverArt>
    with TickerProviderStateMixin {
  late AnimationController _slideController;
  late AnimationController _spinController;
  late Animation<double> _vinylSlideAnimation;
  late Animation<double> _spinSpeedAnimation;
  bool _vinylVisible = false;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 380),
      // Closing is a dismissal, not a reveal: it should feel like the sleeve
      // snapping shut, so it runs about half as long as the opening.
      reverseDuration: const Duration(milliseconds: 260),
      vsync: this,
    );

    _spinController = AnimationController(
      duration: const Duration(seconds: 5),
      vsync: this,
    );

    _spinSpeedAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
      // easeOutCubic is flat at its end, so reversing through it crawled for
      // the first half and then jumped. Ease in on the way back instead.
      reverseCurve: Curves.easeInCubic,
    ));

    _vinylSlideAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
      // easeOutCubic is flat at its end, so reversing through it crawled for
      // the first half and then jumped. Ease in on the way back instead.
      reverseCurve: Curves.easeInCubic,
    ));
  }

  @override
  void didUpdateWidget(_InteractiveCoverArt oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying && _vinylVisible) {
        _spinController.repeat();
      } else {
        _spinController.stop();
      }
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  void _toggleVinyl() {
    HapticFeedback.mediumImpact();
    setState(() {
      _vinylVisible = !_vinylVisible;
    });
    if (_vinylVisible) {
      _slideController.forward();
      if (widget.isPlaying) {
        _spinController.repeat();
      }
    } else {
      _slideController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(widget.colors);
    final provider = _coverProvider(widget.coverUrl);

    Widget coverLayer() {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [safe[0], safe[1], safe[2]],
          ),
          boxShadow: widget.shadow
              ? [
                  BoxShadow(
                    color: safe[3].withOpacity(0.28),
                    blurRadius: 72,
                    spreadRadius: 4,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: safe[2].withOpacity(0.20),
                    blurRadius: 48,
                    spreadRadius: -8,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 32,
                    spreadRadius: -6,
                    offset: const Offset(0, 16),
                  ),
                ]
              : const [],
        ),
        clipBehavior: Clip.antiAlias,
        // Instant cover swap. A 280 ms crossfade drew the old and the new
        // album art on top of each other, which reads as a blurry smear.
        child: AnimatedSwitcher(
          duration: Duration.zero,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: provider == null
              ? Center(
                  key: const ValueKey('empty_cover'),
                  child: Icon(
                    Icons.album_rounded,
                    color: Colors.white.withOpacity(0.42),
                    size: widget.size * 0.32,
                  ),
                )
              : Image(
                  key: ValueKey(widget.coverUrl),
                  image: provider,
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.high,
                  frameBuilder:
                      (context, child, frame, wasSynchronouslyLoaded) {
                    if (wasSynchronouslyLoaded) return child;
                    return AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: Duration.zero,
                      curve: Curves.easeOutCubic,
                      child: child,
                    );
                  },
                  errorBuilder: (_, __, ___) {
                    return Center(
                      child: Icon(
                        Icons.album_rounded,
                        color: Colors.white.withOpacity(0.42),
                        size: widget.size * 0.32,
                      ),
                    );
                  },
                ),
        ),
      );
    }

    Widget artwork = GestureDetector(
      onTap: _toggleVinyl,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedBuilder(
              animation: _slideController,
              builder: (context, child) {
                // Only 8% of the width: at 27% the disc ran off the right
                // edge of the screen instead of peeking out of the sleeve.
                final vinylSlideOffset =
                    _vinylSlideAnimation.value * (widget.size * 0.08);
                return Transform.translate(
                  offset: Offset(vinylSlideOffset, 0),
                  child: Opacity(
                    opacity: _vinylSlideAnimation.value,
                    child: child,
                  ),
                );
              },
              // Centred. The disc is 85% of the box, so without this it sat up
              // and to the left of the cover, and the slide read as the disc
              // floating above the sleeve rather than emerging from its edge.
              // The spin is a transform on its own layer, so it is free.
              child: Center(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _spinController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _spinController.value *
                            6.283 *
                            _spinSpeedAnimation.value,
                        child: child,
                      );
                    },
                    child: _VinylDisc(
                      size: widget.size * 0.85,
                      coverUrl: widget.coverUrl,
                      colors: widget.colors,
                      showGrooves: true,
                    ),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _slideController,
              builder: (context, child) {
                // Same animation as the disc, so the sleeve shuts as quickly as
                // the record slides back in.
                final t = _vinylSlideAnimation.value;
                // Barely shrink (to 85%) and step left just enough to open a
                // gap on the right; the disc is drawn at the same 85% so the
                // two read as one object, not a sleeve next to a bigger disc.
                return Transform.translate(
                  offset: Offset(-t * widget.size * 0.08, 0),
                  child: Transform.scale(
                    scale: 1 - 0.15 * t,
                    child: child,
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kArtworkRadius),
                child: coverLayer(),
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.heroTag != null) {
      artwork = Hero(tag: widget.heroTag!, child: artwork);
    }

    return artwork;
  }
}

// ─── Lyrics Sheet ───────────────────────────────────────────────────────────
class _LyricsResult {
  final String trackName;
  final String artistName;
  final String? plainLyrics;
  final String? syncedLyrics;

  const _LyricsResult({
    required this.trackName,
    required this.artistName,
    this.plainLyrics,
    this.syncedLyrics,
  });

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;
}

class _LyricLine {
  final Duration time;
  final String text;

  const _LyricLine({required this.time, required this.text});
}

class _LyricsSheet extends StatefulWidget {
  final AudioPlayer player;
  final Map<String, String> meta;
  final List<Color> colors;

  const _LyricsSheet({
    required this.player,
    required this.meta,
    required this.colors,
  });

  @override
  State<_LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<_LyricsSheet> {
  late final Future<_LyricsResult?> _lyricsFuture;
  final ScrollController _scrollController = ScrollController();
  int _lastActiveLine = -1;

  @override
  void initState() {
    super.initState();
    _lyricsFuture = _fetchLyrics();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<_LyricsResult?> _fetchLyrics() async {
    final title = (widget.meta['title'] ?? '').trim();
    final artist = (widget.meta['artist'] ?? '').trim();

    if (title.isEmpty) return null;

    final params = <String, String>{'track_name': title};

    if (artist.isNotEmpty && artist != 'Unknown Artist') {
      params['artist_name'] = artist;
    }

    Future<List<dynamic>> request(Uri uri) async {
      final res = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'InfameApp/1.0',
        },
      );

      if (res.statusCode != 200) return [];
      final decoded = json.decode(res.body);
      return decoded is List ? decoded : [];
    }

    List<dynamic> results =
        await request(Uri.https('lrclib.net', '/api/search', params));

    if (results.isEmpty) {
      final fallbackQuery = artist.isNotEmpty && artist != 'Unknown Artist'
          ? '$artist $title'
          : title;
      results = await request(
          Uri.https('lrclib.net', '/api/search', {'q': fallbackQuery}));
    }

    if (results.isEmpty) return null;

    Map<String, dynamic>? best;

    for (final item in results) {
      if (item is! Map<String, dynamic>) continue;
      final synced = item['syncedLyrics'];
      if (synced is String && synced.trim().isNotEmpty) {
        best = item;
        break;
      }
      best ??= item;
    }

    if (best == null) return null;

    return _LyricsResult(
      trackName: (best['trackName'] ?? title).toString(),
      artistName: (best['artistName'] ?? artist).toString(),
      plainLyrics: best['plainLyrics']?.toString(),
      syncedLyrics: best['syncedLyrics']?.toString(),
    );
  }

  List<_LyricLine> _parseSyncedLyrics(String raw) {
    final lines = <_LyricLine>[];

    for (final rawLine in raw.split(String.fromCharCode(10))) {
      final line = rawLine.trim();
      if (!line.startsWith('[')) continue;

      final end = line.indexOf(']');
      if (end <= 1) continue;

      final stamp = line.substring(1, end);
      final text = line.substring(end + 1).trim();
      if (text.isEmpty) continue;

      final timeParts = stamp.split(':');
      if (timeParts.length != 2) continue;

      final minutes = int.tryParse(timeParts[0]) ?? 0;
      final secondParts = timeParts[1].split('.');
      final seconds = int.tryParse(secondParts[0]) ?? 0;
      final fraction = secondParts.length > 1 ? secondParts[1] : '0';
      final padded = fraction.padRight(3, '0');
      final millis = int.tryParse(padded.substring(0, 3)) ?? 0;

      lines.add(
        _LyricLine(
          time: Duration(
              minutes: minutes, seconds: seconds, milliseconds: millis),
          text: text,
        ),
      );
    }

    lines.sort((a, b) => a.time.compareTo(b.time));
    return lines;
  }

  int _activeLineIndex(List<_LyricLine> lines, Duration pos) {
    if (lines.isEmpty) return -1;

    int active = 0;
    for (int i = 0; i < lines.length; i++) {
      if (pos >= lines[i].time) {
        active = i;
      } else {
        break;
      }
    }

    return active;
  }

  void _scrollToActiveLine(int active) {
    if (active == _lastActiveLine || !_scrollController.hasClients) return;
    _lastActiveLine = active;

    final target =
        (active * 44.0).clamp(0.0, _scrollController.position.maxScrollExtent);

    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _safeColors(widget.colors);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: BoxDecoration(
          color: _bg.withOpacity(0.96),
          borderRadius: BorderRadius.zero,
          border:
              Border(top: BorderSide(color: Colors.white.withOpacity(0.12))),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors[0].withOpacity(0.34),
              _bg.withOpacity(0.98),
              Colors.black,
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 34),
                    ),
                    const Spacer(),
                    Text(
                      'Lyrics',
                      style: _interStyle(
                          fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    const Spacer(),
                    const SizedBox(width: 48),
                  ],
                ),
                Text(
                  '${widget.meta['title'] ?? ''} • ${widget.meta['artist'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _interStyle(
                    color: _textSub,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                Expanded(
                  child: FutureBuilder<_LyricsResult?>(
                    future: _lyricsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return Center(
                            child: CircularProgressIndicator(color: colors[1]));
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Could not load lyrics.',
                            style: _interStyle(
                                color: _textSub, fontWeight: FontWeight.w700),
                          ),
                        );
                      }

                      final result = snapshot.data;
                      if (result == null ||
                          (!result.hasSynced && !result.hasPlain)) {
                        return Center(
                          child: Text(
                            'No lyrics found for this track.',
                            textAlign: TextAlign.center,
                            style: _interStyle(
                                color: _textSub, fontWeight: FontWeight.w700),
                          ),
                        );
                      }

                      if (result.hasSynced) {
                        final lines = _parseSyncedLyrics(result.syncedLyrics!);

                        if (lines.isNotEmpty) {
                          return StreamBuilder<Duration>(
                            stream: widget.player.positionStream,
                            builder: (context, posSnap) {
                              final pos = posSnap.data ?? Duration.zero;
                              final active = _activeLineIndex(lines, pos);

                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _scrollToActiveLine(active);
                              });

                              return ListView.builder(
                                controller: _scrollController,
                                physics: const BouncingScrollPhysics(),
                                padding:
                                    const EdgeInsets.only(top: 80, bottom: 160),
                                itemCount: lines.length,
                                itemBuilder: (context, i) {
                                  final isActive = i == active;
                                  return AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOutCubic,
                                    style: _interStyle(
                                      fontSize: isActive ? 23 : 19,
                                      height: 1.35,
                                      fontWeight: isActive
                                          ? FontWeight.w900
                                          : FontWeight.w700,
                                      color: isActive
                                          ? Colors.white
                                          : Colors.white.withOpacity(0.38),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8),
                                      child: Text(lines[i].text),
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        }
                      }

                      final plain =
                          result.plainLyrics ?? result.syncedLyrics ?? '';

                      return SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Text(
                          plain,
                          style: _interStyle(
                            fontSize: 18,
                            height: 1.55,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withOpacity(0.86),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Lyrics by LRCLIB',
                  style: _interStyle(
                    color: _textSub,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Queue Sheet ────────────────────────────────────────────────────────────
class _QueueSheet extends StatelessWidget {
  final List<Color> colors;
  final Future<void> Function(drive.File track, int index) onPlayFromQueue;
  final void Function(int index)? onRemoveQueueItemAt;
  final VoidCallback? onClearUpcomingQueue;
  final Map<String, int> knownTrackDurationsMs;
  final Map<String, Duration> knownTrackDurations;
  final String? Function(drive.File track, int index)? coverFor;

  const _QueueSheet({
    required this.colors,
    required this.onPlayFromQueue,
    this.onRemoveQueueItemAt,
    this.onClearUpcomingQueue,
    required this.knownTrackDurationsMs,
    required this.knownTrackDurations,
    this.coverFor,
  });

  @override
  Widget build(BuildContext context) {
    final safe = _safeColors(colors);

    return Container(
      height: MediaQuery.of(context).size.height * 0.62,
      decoration: BoxDecoration(
        // Opaque: the queue is a list to read, not glass to see through.
        color: _bg,
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.10))),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              safe[1].withOpacity(0.14),
              _bg.withOpacity(0.0),
            ],
            stops: const [0.0, 0.22],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 34),
                    ),
                    const Spacer(),
                    Text(
                      'Queue',
                      style: _interStyle(
                          fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    const Spacer(),
                    const SizedBox(width: 48),
                  ],
                ),
                Text(
                  '${_nowPlaying.queue.length} tracks',
                  style: _interStyle(
                    color: _textSub,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: RepaintBoundary(
                    child: ListenableBuilder(
                      listenable: _nowPlaying,
                      builder: (context, _) {
                        if (_nowPlaying.queue.isEmpty) {
                          return Center(
                            child: Text(
                              'Queue is empty.',
                              style: _interStyle(
                                  color: _textSub,
                                  fontWeight: FontWeight.w700),
                            ),
                          );
                        }

                        final queue = _nowPlaying.queue;
                        final activeIndex = _nowPlaying.queueIndex.clamp(
                          0,
                          queue.length - 1,
                        );
                        final upcomingTracks = queue.sublist(activeIndex + 1);

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Now Playing',
                              style: _interStyle(
                                color: _textSub,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: _buildQueueRow(
                                context,
                                track: queue[activeIndex],
                                index: activeIndex,
                                isActive: true,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Row(
                                children: [
                                  Text(
                                    'Up Next',
                                    style: _interStyle(
                                      color: _textSub,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (upcomingTracks.isNotEmpty &&
                                      onClearUpcomingQueue != null)
                                    TextButton(
                                      onPressed: onClearUpcomingQueue,
                                      child: Text(
                                        'Clear Queue',
                                        style: _interStyle(
                                          color: safe[1],
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: upcomingTracks.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      child: Text(
                                        'No upcoming songs.',
                                        style: _interStyle(
                                          color: _textSub,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  // Hold a song and drag it: the order is the
                                  // whole point of looking at the queue.
                                  : ReorderableListView.builder(
                                      padding: const EdgeInsets.only(bottom: 24),
                                      physics:
                                          const BouncingScrollPhysics(),
                                      buildDefaultDragHandles: false,
                                      itemCount: upcomingTracks.length,
                                      onReorder: (oldIndex, newIndex) {
                                        if (newIndex > oldIndex) newIndex -= 1;
                                        _appState?._reorderUpcomingQueue(
                                            oldIndex, newIndex);
                                      },
                                      itemBuilder: (context, i) {
                                        final trackIndex = activeIndex + 1 + i;
                                        final track = queue[trackIndex];
                                        return ReorderableDelayedDragStartListener(
                                          key: ValueKey(
                                              'queue-item-${track.id}-$i'),
                                          index: i,
                                          child: _buildQueueRow(
                                            context,
                                            track: track,
                                            index: trackIndex,
                                            isActive: false,
                                            allowRemove:
                                                onRemoveQueueItemAt != null,
                                            showDivider:
                                                trackIndex != queue.length - 1,
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _queueArtwork(drive.File track, int index) {
    final provider =
        _coverProvider(coverFor?.call(track, index), cacheSize: 128);
    const size = 44.0;

    Widget fallback() => Container(
          width: size,
          height: size,
          color: Colors.white.withOpacity(0.07),
          alignment: Alignment.center,
          child: Icon(Icons.music_note_rounded, size: 20, color: _textSub),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: provider == null
          ? fallback()
          : Image(
              image: provider,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => fallback(),
            ),
    );
  }

  Widget _buildQueueRow(
    BuildContext context, {
    required drive.File track,
    required int index,
    required bool isActive,
    bool allowRemove = false,
    bool showDivider = false,
  }) {
    final safe = _safeColors(colors);
    final meta = DriveUtils.getTrackMeta(track);
    final trackKey = track.id ?? '';

    Duration? duration;
    final durationMs = knownTrackDurationsMs[trackKey];
    if (durationMs != null && durationMs > 0) {
      duration = Duration(milliseconds: durationMs);
    } else {
      duration = knownTrackDurations[trackKey];
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () async {
            await onPlayFromQueue(track, index);
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: isActive
                ? BoxDecoration(
                    color: safe[1].withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: safe[1].withOpacity(0.38),
                    ),
                  )
                : null,
            child: Row(
              children: [
                _queueArtwork(track, index),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        meta['title'] ?? 'Unknown',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _interStyle(
                          color: isActive ? safe[1] : _textPri,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        meta['artist'] ?? 'Unknown Artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _interStyle(
                          color: _textSub,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (duration != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                      style: _interStyle(
                        color: _textSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (isActive)
                  Icon(Icons.graphic_eq_rounded, color: safe[1], size: 22),
                if (!isActive && allowRemove)
                  IconButton(
                    onPressed: () => onRemoveQueueItemAt?.call(index),
                    icon: Icon(Icons.close_rounded,
                        color: _textSub.withOpacity(0.9), size: 20),
                    splashRadius: 18,
                  ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.only(left: 66, right: 10),
            child: Container(
              height: 0.6,
              color: Colors.white.withOpacity(0.07),
            ),
          ),
      ],
    );
  }
}

// ─── Floating Player Bar ────────────────────────────────────────────────────
class _PlayerFloatingBar extends StatelessWidget {
  final AudioPlayer player;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onOpenNowPlaying;
  final Future<void> Function(drive.File track, int index) onPlayFromQueue;
  final drive.File? Function() resolveMiniPlayerTrack;
  final bool isDarkMode;
  final Map<String, int> knownTrackDurationsMs;
  final Map<String, Duration> knownTrackDurations;

  const _PlayerFloatingBar({
    required this.player,
    required this.onNext,
    required this.onPrev,
    required this.onOpenNowPlaying,
    required this.onPlayFromQueue,
    required this.resolveMiniPlayerTrack,
    required this.isDarkMode,
    required this.knownTrackDurationsMs,
    required this.knownTrackDurations,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _nowPlaying,
      builder: (ctx, _) {
        final track = resolveMiniPlayerTrack();
        if (track == null) return const SizedBox.shrink();

        final meta = DriveUtils.getTrackMeta(track);
        final coverUrl = _nowPlaying.currentCoverUrl;
        final colors = _safeColors(_nowPlaying.dynamicColors);

        return StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          builder: (_, stateSnap) {
            final state = stateSnap.data;
            final isPlaying = state?.playing ?? false;
            final isLoading =
                state?.processingState == ProcessingState.loading ||
                    state?.processingState == ProcessingState.buffering;

            final bgColor = isDarkMode ? _darkBg : _lightGlassBase;

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                debugPrint('MiniPlayer tapped -> opening Now Playing');
                onOpenNowPlaying();
              },
              behavior: HitTestBehavior.opaque,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                    height: 82,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? bgColor.withOpacity(0.94)
                          : _lightGlassBase.withOpacity(0.96),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDarkMode
                            ? Colors.white.withOpacity(0.12)
                            : _lightText.withOpacity(0.08),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.32),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                          child: Row(
                            children: [
                              AspectRatio(
                                aspectRatio: 1.0,
                                child: _PremiumCoverArt(
                                  heroTag: 'now_playing_artwork',
                                  coverUrl: coverUrl,
                                  colors: colors,
                                  size: 58,
                                  radius: kArtworkRadius,
                                  shadow: false,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                // Instant swap. The crossfade drew the old and
                                // the new title on top of each other for 240 ms,
                                // which read as a blur on every track change.
                                child: KeyedSubtree(
                                  key: ValueKey(
                                      '${track.id}_${meta['title']}_${meta['artist']}'),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        meta['title'] ?? 'Unknown',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _interStyle(
                                          fontSize: 15,
                                          height: 1.05,
                                          fontWeight: FontWeight.w800,
                                          color: isDarkMode
                                              ? Colors.white
                                              : _lightText,
                                          letterSpacing: -0.35,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        meta['artist'] ?? 'Unknown Artist',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _interStyle(
                                          fontSize: 12,
                                          height: 1.05,
                                          fontWeight: FontWeight.w600,
                                          color: isDarkMode
                                              ? Colors.white.withOpacity(0.70)
                                              : _lightSubtext,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  if (isLoading) return;
                                  HapticFeedback.lightImpact();
                                  isPlaying ? player.pause() : player.play();
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.white.withOpacity(0.20)
                                        : _lightAccentPink.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  // No fade: cross-fading play into pause
                                  // overlaps the two glyphs into a blur.
                                  child: AnimatedContentSwap(
                                    swapKey:
                                        'mini-action-$isLoading-$isPlaying',
                                    duration: Duration.zero,
                                    child: isLoading
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : _lightAccentPink,
                                              strokeWidth: 2.1,
                                            ),
                                          )
                                        : Icon(
                                            isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            color: isDarkMode
                                                ? Colors.white
                                                : _lightAccentPink,
                                            size: 30,
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onNext();
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.white.withOpacity(0.20)
                                        : _lightAccentPink.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.skip_next_rounded,
                                      color: isDarkMode
                                          ? Colors.white
                                          : _lightAccentPink,
                                      size: 27),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 4,
                          child: StreamBuilder<Duration>(
                            stream: player.positionStream,
                            builder: (_, posSnap) {
                              return StreamBuilder<Duration?>(
                                stream: player.durationStream,
                                builder: (_, durSnap) {
                                  final dur = durSnap.data ?? Duration.zero;
                                  final pos = posSnap.data ?? Duration.zero;
                                  final prog = dur.inMilliseconds > 0
                                      ? (pos.inMilliseconds /
                                              dur.inMilliseconds)
                                          .clamp(0.0, 1.0)
                                      : 0.0;
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: prog,
                                      minHeight: 2.5,
                                      backgroundColor: isDarkMode
                                          ? Colors.white.withOpacity(0.15)
                                          : _lightAccentPink.withOpacity(0.10),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        isDarkMode
                                            ? Colors.white.withOpacity(0.80)
                                            : _lightAccentPink,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
              ),
            );
          },
        );
      },
    );
  }
}

class _PremiumCoverArt extends StatelessWidget {
  final String? heroTag;
  final String? coverUrl;
  final List<Color> colors;
  final double size;
  final double radius;
  final bool shadow;

  const _PremiumCoverArt({
    this.heroTag,
    required this.coverUrl,
    required this.colors,
    required this.size,
    required this.radius,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final provider = _coverProvider(coverUrl);
    final safe = _safeColors(colors);

    Widget artwork = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // Only a placeholder cover gets the album gradient; with real artwork
        // the gradient used to peek out as a pink/purple ring around the edge.
        color: provider == null ? null : const Color(0xFF101014),
        gradient: provider == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [safe[0], safe[1], safe[2]],
              )
            : null,
        boxShadow: shadow
            ? [
                // Soft diffused drop-shadow using album colors
                BoxShadow(
                  color: safe[3].withOpacity(0.28),
                  blurRadius: 72,
                  spreadRadius: 4,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: safe[2].withOpacity(0.20),
                  blurRadius: 48,
                  spreadRadius: -8,
                  offset: const Offset(0, 6),
                ),
                // Dark muted lift from album
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 32,
                  spreadRadius: -6,
                  offset: const Offset(0, 16),
                ),
              ]
            : const [],
      ),
      clipBehavior: Clip.antiAlias,
      // Instant cover swap: see the comment on the other cover widget. The
      // crossfade superimposed two artworks and looked blurry.
      child: AnimatedSwitcher(
        duration: Duration.zero,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: provider == null
            ? Center(
                key: const ValueKey('empty_cover'),
                child: Icon(
                  Icons.album_rounded,
                  color: Colors.white.withOpacity(0.42),
                  size: size * 0.32,
                ),
              )
            : Image(
                key: ValueKey(coverUrl),
                image: provider,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                filterQuality: FilterQuality.high,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: Duration.zero,
                    curve: Curves.easeOutCubic,
                    child: child,
                  );
                },
                errorBuilder: (_, __, ___) {
                  return Center(
                    child: Icon(
                      Icons.album_rounded,
                      color: Colors.white.withOpacity(0.42),
                      size: size * 0.32,
                    ),
                  );
                },
              ),
      ),
    );

    if (heroTag != null) {
      artwork = Hero(tag: heroTag!, child: artwork);
    }

    return artwork;
  }
}

// ─── Fullscreen Player Sheet (Apple Music iOS 17 Style) ─────────────────────
class _FullScreenPlayerSheet extends StatefulWidget {
  final AudioPlayer player;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final Future<void> Function(drive.File track, int index) onPlayFromQueue;
  final void Function(int index)? onRemoveQueueItemAt;
  final VoidCallback? onClearUpcomingQueue;
  final bool isDarkMode;
  final bool embedded;
  final String albumName;
  final bool isLiked;
  final VoidCallback onToggleLiked;
  final Map<String, int> knownTrackDurationsMs;
  final Map<String, Duration> knownTrackDurations;
  final String? Function(drive.File track)? coverForTrack;

  const _FullScreenPlayerSheet({
    required this.player,
    required this.onNext,
    required this.onPrev,
    required this.onPlayFromQueue,
    this.onRemoveQueueItemAt,
    this.onClearUpcomingQueue,
    required this.isDarkMode,
    this.embedded = false,
    this.albumName = '',
    required this.isLiked,
    required this.onToggleLiked,
    required this.knownTrackDurationsMs,
    required this.knownTrackDurations,
    this.coverForTrack,
  });

  @override
  State<_FullScreenPlayerSheet> createState() => _FullScreenPlayerSheetState();
}

class _FullScreenPlayerSheetState extends State<_FullScreenPlayerSheet> {
  String _formatTime(Duration d) {
    final hours = d.inHours;
    final minutes =
        d.inMinutes.remainder(60).toString().padLeft(hours > 0 ? 2 : 1, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');

    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }

  void _openLyricsSheet(
    BuildContext context,
    Map<String, String> meta,
    List<Color> colors,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.70),
      builder: (_) {
        return _LyricsSheet(
          player: widget.player,
          meta: meta,
          colors: colors,
        );
      },
    );
  }

  void _openQueueSheet(BuildContext context, List<Color> colors) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.70),
      // Ease the sheet itself instead of the default spring over a heavily
      // blurred now-playing background.
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 240),
        reverseDuration: Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (_) {
        String? coverFor(drive.File track, int index) {
          if (index == _nowPlaying.queueIndex) {
            final current = (_nowPlaying.currentCoverUrl ?? '').trim();
            if (current.isNotEmpty) return current;
          }
          return widget.coverForTrack?.call(track);
        }

        return _QueueSheet(
          colors: colors,
          onPlayFromQueue: widget.onPlayFromQueue,
          onRemoveQueueItemAt: widget.onRemoveQueueItemAt,
          onClearUpcomingQueue: widget.onClearUpcomingQueue,
          knownTrackDurationsMs: widget.knownTrackDurationsMs,
          knownTrackDurations: widget.knownTrackDurations,
          coverFor: coverFor,
        );
      },
    );
  }

  void _openMoreActions(
    BuildContext context,
    Map<String, String> meta,
    List<Color> colors,
  ) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (sheetContext) {
        final safe = _safeColors(colors);
        final accent = safe[1];
        Widget action({
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
        }) {
          return ListTile(
            leading: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            title: Text(
              title,
              style: _interStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: _interStyle(
                color: Colors.white.withOpacity(0.48),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: onTap,
          );
        }

        return SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF101012),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.44),
                  blurRadius: 28,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                action(
                  icon: Icons.lyrics_rounded,
                  title: 'Lyrics',
                  subtitle: 'Open synced or plain lyrics',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openLyricsSheet(context, meta, colors);
                  },
                ),
                action(
                  icon: Icons.queue_music_rounded,
                  title: 'Queue',
                  subtitle: 'View upcoming tracks',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openQueueSheet(context, colors);
                  },
                ),
                action(
                  icon: Icons.album_rounded,
                  title: 'Sleeve mode',
                  subtitle: 'Coming later as a player style',
                  onTap: () => Navigator.pop(sheetContext),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _nowPlaying,
      builder: (context, _) {
        final track = _nowPlaying.track;
        if (track == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.music_note_rounded,
                    size: 44,
                    color: widget.isDarkMode
                        ? Colors.white.withOpacity(0.62)
                        : _lightAccentPink.withOpacity(0.72),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Nothing playing',
                    style: _interStyle(
                      color: widget.isDarkMode
                          ? Colors.white.withOpacity(0.9)
                          : _lightText,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pick something from Home or Library',
                    textAlign: TextAlign.center,
                    style: _interStyle(
                      color: widget.isDarkMode
                          ? Colors.white.withOpacity(0.55)
                          : _lightSubtext,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final meta = DriveUtils.getTrackMeta(track);
        final coverUrl = _nowPlaying.currentCoverUrl;
        final colors = _safeColors(_nowPlaying.dynamicColors);
        final provider = _coverProvider(coverUrl);
        final media = MediaQuery.of(context);
        final width = media.size.width;
        final height = media.size.height;
        final compact = height <= 720;
        final ultraCompact = height <= 700;
        final maxByHeight = compact ? height * 0.36 : height * 0.42;
        final artworkSize = math.min(math.min(width - 40, 340.0), maxByHeight);

        return StreamBuilder<PlayerState>(
          stream: widget.player.playerStateStream,
          builder: (context, stateSnap) {
            final state = stateSnap.data;
            final isPlaying = state?.playing ?? false;
            final isLoading =
                state?.processingState == ProcessingState.loading ||
                    state?.processingState == ProcessingState.buffering;

            return ClipRRect(
              borderRadius: widget.embedded
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(36)),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: widget.isDarkMode
                          ? const Color(0xFF050508)
                          : _lightBg,
                      child: widget.isDarkMode
                          ? _NeonBlobBackground(isDarkMode: true)
                          : _NeonBlobBackground(isDarkMode: false),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: widget.isDarkMode
                              ? [
                                  Colors.black.withOpacity(0.10),
                                  Colors.black.withOpacity(0.42),
                                ]
                              : [
                                  _lightSurface.withOpacity(0.0),
                                  _lightSurface.withOpacity(0.0),
                                ],
                        ),
                      ),
                    ),
                  ),
                  if (provider != null)
                    Positioned.fill(
                      // 64 σ at this opacity behind the 2× scaled cover is
                      // visually indistinguishable from 160 σ, and far cheaper:
                      // this subtree is rebuilt on every playback event.
                      child: RepaintBoundary(
                        child: Opacity(
                          opacity: widget.isDarkMode ? 0.14 : 0.09,
                          child: Transform.scale(
                            scale: 2.0,
                            // A 24 px decode magnified is the cheapest blur
                            // there is: no filter pass, just texture scaling.
                            child: Image(
                              image: ResizeImage(provider!, width: 24,
                                  height: 24, allowUpscaling: true),
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                              filterQuality: FilterQuality.low,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: widget.isDarkMode
                              ? [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.24),
                                  Colors.black.withOpacity(0.72),
                                ]
                              : [
                                  Colors.transparent,
                                  _lightBg.withOpacity(0.0),
                                  _lightBg.withOpacity(0.0),
                                ],
                          stops: const [0.0, 0.35, 1.0],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        10,
                        22,
                        math.max(20, media.padding.bottom + 4),
                      ),
                      child: Column(
                        children: [
                          if (!widget.embedded) ...[
                            Container(
                              width: 42,
                              height: 5,
                              decoration: BoxDecoration(
                                color: widget.isDarkMode
                                    ? Colors.white.withOpacity(0.34)
                                    : _lightAccentPink.withOpacity(0.34),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ] else
                            const SizedBox(height: 14),
                          Row(
                            children: [
                              widget.embedded
                                  ? const SizedBox(width: 40)
                                  : IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          Navigator.maybePop(context),
                                      icon: Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: widget.isDarkMode
                                              ? Colors.white.withOpacity(0.88)
                                              : _lightText.withOpacity(0.88),
                                          size: 32),
                                    ),
                              const Spacer(),
                              Text(
                                'NOW PLAYING',
                                style: _interStyle(
                                  color: widget.isDarkMode
                                      ? Colors.white.withOpacity(0.46)
                                      : _lightSubtext.withOpacity(0.60),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _openMoreActions(context, meta, colors),
                                icon: Icon(Icons.more_horiz_rounded,
                                    color: widget.isDarkMode
                                        ? Colors.white.withOpacity(0.88)
                                        : _lightText.withOpacity(0.88),
                                    size: 30),
                              ),
                            ],
                          ),
                          SizedBox(height: compact ? 10 : 14),
                          SizedBox(
                            height: artworkSize,
                            child: Center(
                              child: SizedBox(
                                width: artworkSize,
                                height: artworkSize,
                                child: _InteractiveCoverArt(
                                  key: ValueKey('full_cover_$coverUrl'),
                                  heroTag: 'now_playing_artwork',
                                  coverUrl: coverUrl,
                                  colors: colors,
                                  size: artworkSize,
                                  shadow: true,
                                  isPlaying: isPlaying,
                                ),
                              ),
                            ),
                          ),
                          const Spacer(flex: 2),
                          _NowPlayingMetaBlock(
                            meta: {
                              ...meta,
                              if (widget.albumName.isNotEmpty)
                                'album': widget.albumName,
                            },
                            isDarkMode: widget.isDarkMode,
                            compact: compact,
                          ),
                          const Spacer(flex: 1),
                          SizedBox(
                            height: compact ? 56 : 62,
                            child: StreamBuilder<Duration>(
                              stream: widget.player.positionStream,
                              builder: (_, posSnap) {
                                return StreamBuilder<Duration?>(
                                  stream: widget.player.durationStream,
                                  builder: (_, durSnap) {
                                    final pos = posSnap.data ?? Duration.zero;
                                    final dur = durSnap.data ?? Duration.zero;
                                    final max = dur.inMilliseconds > 0
                                        ? dur.inMilliseconds.toDouble()
                                        : 1.0;
                                    final value = pos.inMilliseconds
                                        .toDouble()
                                        .clamp(0.0, max);
                                    final remaining =
                                        dur > pos ? dur - pos : Duration.zero;

                                    return Column(
                                      children: [
                                        SizedBox(
                                          height: compact ? 22 : 24,
                                          child: SliderTheme(
                                            data: SliderTheme.of(context)
                                                .copyWith(
                                              trackHeight: compact ? 2.2 : 2.4,
                                              thumbShape:
                                                  const RoundSliderThumbShape(
                                                enabledThumbRadius: 4.8,
                                              ),
                                              overlayShape:
                                                  const RoundSliderOverlayShape(
                                                overlayRadius: 9,
                                              ),
                                            ),
                                            child: Slider(
                                              value: value,
                                              max: max,
                                              activeColor: widget.isDarkMode
                                                  ? Colors.white
                                                      .withOpacity(0.88)
                                                  : _lightAccentPink,
                                              inactiveColor: widget.isDarkMode
                                                  ? Colors.white
                                                      .withOpacity(0.14)
                                                  : _lightAccentPink
                                                      .withOpacity(0.15),
                                              onChanged: (v) {
                                                widget.player.seek(Duration(
                                                    milliseconds: v.toInt()));
                                              },
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          height: compact ? 12 : 14,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                _formatTime(pos),
                                                style: _interStyle(
                                                    color: widget.isDarkMode
                                                        ? Colors.white
                                                            .withOpacity(0.52)
                                                        : _lightSubtext,
                                                    fontSize:
                                                        compact ? 11 : 11.5,
                                                    fontWeight:
                                                        FontWeight.w700),
                                              ),
                                              Text(
                                                '-${_formatTime(remaining)}',
                                                style: _interStyle(
                                                    color: widget.isDarkMode
                                                        ? Colors.white
                                                            .withOpacity(0.52)
                                                        : _lightSubtext,
                                                    fontSize:
                                                        compact ? 11 : 11.5,
                                                    fontWeight:
                                                        FontWeight.w700),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                          SizedBox(height: ultraCompact ? 2 : 6),
                          SizedBox(
                            height: compact ? 74 : 82,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.skip_previous_rounded,
                                      size: compact ? 36 : 40,
                                      color: widget.isDarkMode
                                          ? Colors.white.withOpacity(0.90)
                                          : _lightAccentPink.withOpacity(0.90)),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    widget.onPrev();
                                  },
                                ),
                                SizedBox(width: compact ? 16 : 24),
                                GestureDetector(
                                  onTap: () {
                                    if (isLoading) return;
                                    HapticFeedback.mediumImpact();
                                    isPlaying
                                        ? widget.player.pause()
                                        : widget.player.play();
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: compact ? 62 : 68,
                                    height: compact ? 62 : 68,
                                    decoration: BoxDecoration(
                                      color: widget.isDarkMode
                                          ? Colors.white.withOpacity(0.10)
                                          : _lightAccentPink.withOpacity(0.10),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: AnimatedContentSwap(
                                        swapKey:
                                            'full-action-$isLoading-$isPlaying',
                                        duration: Duration.zero,
                                        child: isLoading
                                            ? SizedBox(
                                                width: 30,
                                                height: 30,
                                                child:
                                                    CircularProgressIndicator(
                                                  color: widget.isDarkMode
                                                      ? Colors.white
                                                      : _lightAccentPink,
                                                  strokeWidth: 2.0,
                                                ),
                                              )
                                            : Icon(
                                                isPlaying
                                                    ? Icons.pause_rounded
                                                    : Icons.play_arrow_rounded,
                                                color: widget.isDarkMode
                                                    ? Colors.white
                                                    : _lightAccentPink,
                                                size: compact ? 44 : 48,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: compact ? 16 : 24),
                                IconButton(
                                  icon: Icon(Icons.skip_next_rounded,
                                      size: compact ? 36 : 40,
                                      color: widget.isDarkMode
                                          ? Colors.white.withOpacity(0.90)
                                          : _lightAccentPink.withOpacity(0.90)),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    widget.onNext();
                                  },
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: ultraCompact ? 2 : 6),
                          _SystemVolumeSlider(isDarkMode: widget.isDarkMode),
                          SizedBox(height: ultraCompact ? 8 : 12),
                          const Spacer(flex: 1),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _PremiumActionButton(
                                icon: widget.isLiked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                label: 'Liked',
                                onTap: widget.onToggleLiked,
                                colors: colors,
                                isDarkMode: widget.isDarkMode,
                              ),
                              _PremiumActionButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Lyrics',
                                onTap: () =>
                                    _openLyricsSheet(context, meta, colors),
                                colors: colors,
                                isDarkMode: widget.isDarkMode,
                              ),
                              _PremiumActionButton(
                                icon: Icons.format_list_bulleted_rounded,
                                label: 'Queue',
                                onTap: () => _openQueueSheet(context, colors),
                                colors: colors,
                                isDarkMode: widget.isDarkMode,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _PremiumActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final List<Color> colors;
  final bool isDarkMode;

  const _PremiumActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.colors,
    this.isDarkMode = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        // A solid tint, not a backdrop blur: three of these sit on the now
        // playing screen and each one cost a full backdrop pass per frame.
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.14)
                  : _lightSurface.withOpacity(0.75),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDarkMode
                    ? Colors.white.withOpacity(0.08)
                    : _lightAccentPink.withOpacity(0.20),
                width: 0.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    color: isDarkMode
                        ? Colors.white.withOpacity(0.92)
                        : _lightAccentPink,
                    size: 21),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: _interStyle(
                    color: isDarkMode
                        ? Colors.white.withOpacity(0.70)
                        : _lightText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
        ),
      ),
    );
  }
}

class _AudioQualityBadge extends StatelessWidget {
  final drive.File track;
  final Duration? duration;
  final Color accent;

  const _AudioQualityBadge({
    required this.track,
    required this.duration,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final label = DriveUtils.audioQualityLabel(track, duration)
        .replaceAll(' • ', '  •  ')
        .toUpperCase();

    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: _interStyle(
        color: Colors.white.withOpacity(0.58),
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
      ),
    );
  }
}

// ─── System Volume Slider ───────────────────────────────────────────────────
class _SystemVolumeSlider extends StatefulWidget {
  final bool isDarkMode;
  const _SystemVolumeSlider({this.isDarkMode = true});

  @override
  State<_SystemVolumeSlider> createState() => _SystemVolumeSliderState();
}

class _SystemVolumeSliderState extends State<_SystemVolumeSlider> {
  double _volume = 0.5;

  @override
  void initState() {
    super.initState();
    VolumeController.instance.showSystemUI = false;
    VolumeController.instance.getVolume().then((vol) {
      if (mounted) setState(() => _volume = vol);
    });
    VolumeController.instance.addListener((vol) {
      if (mounted) setState(() => _volume = vol);
    }, fetchInitialVolume: true);
  }

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2.6,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.0),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
      ),
      child: Slider(
        value: _volume,
        activeColor: widget.isDarkMode
            ? Colors.white.withOpacity(0.60)
            : _lightAccentPink,
        inactiveColor: widget.isDarkMode
            ? Colors.white.withOpacity(0.10)
            : _lightAccentPink.withOpacity(0.14),
        onChanged: (v) {
          VolumeController.instance.setVolume(v);
          setState(() => _volume = v);
        },
      ),
    );
  }
}
