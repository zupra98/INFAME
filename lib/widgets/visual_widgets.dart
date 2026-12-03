part of '../main.dart';

class _NeonBlobBackground extends StatelessWidget {
  final bool isDarkMode;

  const _NeonBlobBackground({required this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    final purpleOpacity = isDarkMode ? 0.8 : 0.6;
    final magentaOpacity = isDarkMode ? 0.7 : 0.5;

    return RepaintBoundary(
      child: Container(
        color: isDarkMode ? const Color(0xFF050508) : _lightBg,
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
                colors: isDarkMode
                    ? [
                        _neonPurple.withOpacity(purpleOpacity),
                        _neonMagenta.withOpacity(magentaOpacity * 0.5),
                        Colors.transparent,
                      ]
                    : [
                        _lightAccentPurple.withOpacity(purpleOpacity),
                        _lightAccentPink.withOpacity(magentaOpacity * 0.5),
                        Colors.transparent,
                      ],
              ),
            ),
            // Bottom Right Magenta Blob
            Positioned(
              bottom: -180,
              right: -160,
              child: _GlowBlob(
                isDarkMode: isDarkMode,
                size: 420,
                colors: isDarkMode
                    ? [
                        _neonMagenta.withOpacity(magentaOpacity),
                        _neonPurple.withOpacity(purpleOpacity * 0.5),
                        Colors.transparent,
                      ]
                    : [
                        _lightAccentMagenta.withOpacity(magentaOpacity),
                        _lightAccentPurple.withOpacity(purpleOpacity * 0.5),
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
                colors: isDarkMode
                    ? [
                        _neonPurple.withOpacity(purpleOpacity * 0.6),
                        _neonMagenta.withOpacity(magentaOpacity * 0.4),
                        Colors.transparent,
                      ]
                    : [
                        _lightAccentPurple.withOpacity(purpleOpacity * 0.6),
                        _lightAccentPink.withOpacity(magentaOpacity * 0.4),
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
                              Colors.black.withOpacity(0.10),
                              Colors.black.withOpacity(0.42),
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

  const _GlowBlob({
    required this.size,
    required this.colors,
    this.isDarkMode = true,
  });

  @override
  Widget build(BuildContext context) {
    // No blur filter: a multi-stop radial falloff with a pink tilt and a
    // lowered peak reads like the old blurred blob, without an offscreen
    // filtered texture to keep and re-composite on every repaint. The blob is
    // drawn slightly larger to make up for the spread the blur used to add.
    final pink = isDarkMode ? _neonMagenta : _lightAccentPink;
    final core = Color.lerp(colors[0], pink, 0.45)!;
    final edge = Color.lerp(colors[1], pink, 0.25)!;
    final peak = (colors[0].a * 0.62).clamp(0.0, 0.92).toDouble();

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
