import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musix/utils/cover_hue_sampler.dart';

/// A cover like The Low End Theory: red art, green lettering on black, with
/// dark olive blend pixels at the border between them.
Uint8List _redAndGreenCover({int olivePixels = 60}) {
  const side = 64;
  final bytes = Uint8List(side * side * 4);
  void put(int index, int r, int g, int b) {
    final offset = index * 4;
    bytes[offset] = r;
    bytes[offset + 1] = g;
    bytes[offset + 2] = b;
    bytes[offset + 3] = 255;
  }

  final total = side * side;
  for (var i = 0; i < total; i++) {
    final x = i % side;
    if (x < side ~/ 2) {
      put(i, 224, 0, 8);
    } else if (i % 3 == 0) {
      put(i, 0, 156, 3);
    } else {
      put(i, 0, 0, 0);
    }
  }
  for (var i = 0; i < olivePixels; i++) {
    put(total - 1 - i, 68, 57, 0);
  }
  return bytes;
}

void main() {
  test('keeps the artwork red and green, never the olive blend', () {
    final colors = coverHuesFromRgba(_redAndGreenCover());

    expect(colors.length, greaterThanOrEqualTo(2));
    final hues = colors.map((c) => HSLColor.fromColor(c).hue).toList();
    double hueDistance(double a, double b) {
      final raw = (a - b).abs() % 360;
      return raw > 180 ? 360 - raw : raw;
    }

    double nearest(double target) =>
        hues.map((hue) => hueDistance(hue, target)).reduce((a, b) => a < b ? a : b);

    expect(nearest(0), lessThan(20), reason: 'red of the artwork');
    expect(nearest(120), lessThan(20), reason: 'green of the artwork');
    for (final hue in hues) {
      expect(hue > 55 && hue < 90, isFalse, reason: 'olive blend at $hue°');
    }
  });

  test('keeps the cover grey when the cover has no hue', () {
    final bytes = Uint8List(32 * 32 * 4);
    for (var i = 0; i < bytes.length; i += 4) {
      bytes[i] = 120;
      bytes[i + 1] = 120;
      bytes[i + 2] = 120;
      bytes[i + 3] = 255;
    }
    final colors = coverHuesFromRgba(bytes);
    expect(colors, hasLength(1));
    expect(colors.single.r, closeTo(120 / 255, 0.01));
    expect(colors.single.g, closeTo(120 / 255, 0.01));
    expect(colors.single.b, closeTo(120 / 255, 0.01));
  });

  test('returns nothing for a fully transparent cover', () {
    final bytes = Uint8List(16 * 16 * 4);
    expect(coverHuesFromRgba(bytes), isEmpty);
  });
}
