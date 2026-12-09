part of '../main.dart';

/// Glow colours cannot be pure black or white: clamp lightness so the blob
/// still reads over the glass, and floor the saturation so a grey cover does
/// not turn the whole app grey.
Color _tuneBackdropColor(Color color, bool isDarkMode) {
  final hsl = HSLColor.fromColor(color);
  // Keep the colour near its own lightness: pushing a red up to 0.6 turned
  // every warm cover pink, and dropping it to 0.3 turned the same red maroon.
  final lightness = isDarkMode
      ? hsl.lightness.clamp(0.34, 0.46)
      : hsl.lightness.clamp(0.52, 0.72);
  // A grey cover has no hue to speak of; forcing saturation on it would turn
  // the whole background maroon. Only colourful covers get a saturation floor.
  final saturation = hsl.saturation < 0.18
      ? hsl.saturation
      : hsl.saturation.clamp(0.35, 0.95);
  return hsl
      .withLightness(lightness.toDouble())
      .withSaturation(saturation.toDouble())
      .toColor();
}

/// The three most colourful distinct hues in an album palette. A cover that
/// is mostly black would otherwise hand the backdrop its near-black "colour"
/// first, and the whole background would stay grey however colourful the art
/// is.
List<Color> _blobPaletteFrom(List<Color> palette) {
  // Score by how much colour a sample can actually contribute to a glow:
  // saturation alone picked near-black olive blends (the anti-aliased seam
  // between red and green art) as a hue, which is what read as lime.
  double score(Color color) {
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness < 0.18 || hsl.lightness > 0.92) return -1;
    return hsl.saturation * (0.35 + hsl.lightness);
  }

  final sorted = List<Color>.from(palette)
    ..sort((a, b) => score(b).compareTo(score(a)));
  final picked = <Color>[];
  for (final color in sorted) {
    if (score(color) < 0) continue;
    final hue = HSLColor.fromColor(color).hue;
    final tooClose = picked.any((other) {
      final diff = (HSLColor.fromColor(other).hue - hue).abs() % 360;
      return diff < 25 || diff > 335;
    });
    if (tooClose) continue;
    picked.add(color);
    if (picked.length == 3) break;
  }
  return picked;
}

class _NeonBlobBackground extends StatefulWidget {
  final bool isDarkMode;

  /// Colours taken from the playing album's cover. Null keeps the app's own
  /// purple and magenta, which is what every screen used before.
  final List<Color>? palette;

  const _NeonBlobBackground({required this.isDarkMode, this.palette});

  @override
  State<_NeonBlobBackground> createState() => _NeonBlobBackgroundState();
}

class _NeonBlobBackgroundState extends State<_NeonBlobBackground>
    with SingleTickerProviderStateMixin {
  /// Long enough to read as a fade, short enough to feel immediate.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: 1,
  );
  /// The palette the screen is fading away from.
  List<Color>? _previous;

  @override
  void initState() {
    super.initState();
    _fade.addStatusListener((status) {
      if (status == AnimationStatus.completed && _previous != null) {
        setState(() => _previous = null);
      }
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  bool _samePalette(List<Color>? a, List<Color>? b) {
    if (a == null || b == null) return a == null && b == null;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].toARGB32() != b[i].toARGB32()) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant _NeonBlobBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_samePalette(oldWidget.palette, widget.palette)) return;
    // Turning the switch off, or a screen with no cover yet, snaps instead:
    // dissolving into the app's own purple would read as a glitch.
    if (oldWidget.palette == null || widget.palette == null) {
      _previous = null;
      _fade.value = 1;
      return;
    }
    _previous = oldWidget.palette;
    _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final previous = _previous;
    if (previous == null) return _buildBackdrop(widget.palette);

    // A dissolve of the two finished looks, not a mix of their colours.
    // Lerping slot by slot sent a yellow record through olive and could swap
    // which cover colour a glow used, which read as a jump in the middle.
    return AnimatedBuilder(
      animation: _fade,
      builder: (_, __) {
        if (_fade.isCompleted) return _buildBackdrop(widget.palette);
        return Stack(
          fit: StackFit.expand,
          children: [
            _buildBackdrop(previous),
            Opacity(
              opacity: Curves.easeInOut.transform(_fade.value),
              child: _buildBackdrop(widget.palette),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBackdrop(List<Color>? palette) {
    final isDarkMode = widget.isDarkMode;
    // Album art is usually far more saturated than the old purple default,
    // so the blobs have to be allowed to show it instead of sitting at half
    // strength behind the scrim.
    final purpleOpacity = isDarkMode ? 0.78 : 0.62;
    final magentaOpacity = isDarkMode ? 0.62 : 0.5;

    // Art mode before the cover has been read still holds the app palette.
    // Painting it gave the pink and blue flash that read as the screen
    // turning blue and purple, so that state stays neutral instead.
    final artPalette = palette == null
        ? null
        : (_isArtPalette(palette)
            ? palette
            : <Color>[palette.first, palette.first]);

    final tuned = artPalette == null
        ? null
        : [
            for (final color in _blobPaletteFrom(artPalette))
              _tuneBackdropColor(color, isDarkMode),
          ];
    // A palette with art colours must never borrow the app's purple or
    // magenta: an album whose cover has one usable hue filled the missing
    // slots with magenta, and the top-right blob read pink over red art.
    final hasArt = tuned != null && tuned.isNotEmpty;
    final fallbackGlow =
        artPalette?.first ?? (isDarkMode ? _neonPurple : _lightAccentPurple);
    final primary = hasArt ? tuned.first : fallbackGlow;
    final secondary = hasArt && tuned.length > 1 ? tuned[1] : primary;
    final tertiary = hasArt && tuned.length > 2 ? tuned[2] : secondary;

    // With art colours the base itself carries a tint of the album's colour.
    // A pure near-black base left the screen looking black with a faint halo
    // rather than an album-coloured room.
    final baseColor = artPalette == null
        ? (isDarkMode ? const Color(0xFF050508) : _lightBg)
        : Color.alphaBlend(
            primary.withOpacity(isDarkMode ? 0.12 : 0.08),
            isDarkMode ? const Color(0xFF050508) : _lightBg,
          );

    return RepaintBoundary(
      child: Container(
        color: baseColor,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Top Left Purple Blob
            Positioned(
              top: -130,
              left: -120,
              child: _GlowBlob(
                isDarkMode: isDarkMode,
                size: 360,
                // With art colours the blob keeps its own hue; the magenta
                // tilt is only for the app's own purple-and-pink blend.
                tilt: artPalette == null ? secondary : primary,
                colors: [
                  primary.withOpacity(purpleOpacity),
                  (artPalette == null ? secondary : primary)
                      .withOpacity(magentaOpacity * 0.5),
                  Colors.transparent,
                ],
              ),
            ),
            // Second colour. With album art it sits top-right: the bottom
            // right is covered by the mini player and the nav pill, so a green
            // glow placed there was invisible and the screen read as one flat
            // red.
            Positioned(
              top: artPalette == null ? null : -160,
              bottom: artPalette == null ? -180 : null,
              right: -160,
              child: _GlowBlob(
                isDarkMode: isDarkMode,
                size: 420,
                tilt: artPalette == null ? primary : secondary,
                colors: [
                  secondary.withOpacity(magentaOpacity),
                  (artPalette == null ? primary : secondary)
                      .withOpacity(purpleOpacity * 0.5),
                  Colors.transparent,
                ],
              ),
            ),
            // Bottom Left Purple Blob
            Positioned(
              bottom: -130,
              left: 20,
              child: _GlowBlob(
                isDarkMode: isDarkMode,
                size: 380,
                tilt: artPalette == null ? secondary : tertiary,
                colors: [
                  tertiary.withOpacity(purpleOpacity * 0.8),
                  (artPalette == null ? secondary : tertiary)
                      .withOpacity(magentaOpacity * 0.45),
                  Colors.transparent,
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDarkMode
                          ? [
                              Colors.black.withOpacity(0.04),
                              Colors.black.withOpacity(0.28),
                            ]
                          : [
                              Colors.white.withOpacity(0.10),
                              Colors.white.withOpacity(0.55),
                            ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final double size;
  final List<Color> colors;
  final bool isDarkMode;

  /// The colour the glow is pulled towards. It used to be the app's magenta
  /// always, which tinted every album's background pink.
  final Color? tilt;

  const _GlowBlob({
    required this.size,
    required this.colors,
    this.isDarkMode = true,
    this.tilt,
  });

  @override
  Widget build(BuildContext context) {
    // No blur filter: a multi-stop radial falloff with a pink tilt and a
    // lowered peak reads like the old blurred blob, without an offscreen
    // filtered texture to keep and re-composite on every repaint. The blob is
    // drawn slightly larger to make up for the spread the blur used to add.
    final tiltColor = tilt ?? (isDarkMode ? _neonMagenta : _lightAccentPink);
    final core = Color.lerp(colors[0], tiltColor, 0.45)!;
    final edge = Color.lerp(colors[1], tiltColor, 0.25)!;
    final peak = (colors[0].a * 0.70).clamp(0.0, 0.88).toDouble();

    const steps = 8;
    final palette = <Color>[
      for (var i = 0; i < steps; i++)
        Color.lerp(core, edge, i / (steps - 1))!.withOpacity(
          peak * math.pow(1 - i / (steps - 1), 2.0).toDouble(),
        ),
    ];
    final stops = <double>[for (var i = 0; i < steps; i++) i / (steps - 1)];

    return IgnorePointer(
      child: Container(
        width: size * 1.25,
        height: size * 1.25,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: palette, stops: stops),
        ),
      ),
    );
  }
}
