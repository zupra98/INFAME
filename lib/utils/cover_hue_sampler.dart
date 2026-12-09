import 'dart:typed_data';

import 'package:flutter/material.dart';

/// The most saturated hues of a cover, read straight from its RGBA pixels.
///
/// Every returned colour is the average of the pixels in one hue bucket, so it
/// is a colour the artwork really contains. Grey, near-black and near-white
/// pixels are skipped because they carry no hue of their own, and hue buckets
/// that sit close together are merged, so the list is short and distinct.
///
/// Blends are deliberately not produced: mixing a cover's red and green gives
/// olive, and an olive colour is what made the backdrop look lime.
///
/// A cover with no hue at all (black-and-white art) still gets one entry: the
/// average grey of its pixels. Returning nothing made those albums fall back
/// to the app's blue palette, so a grey cover painted the screen blue.
List<Color> coverHuesFromRgba(Uint8List rgba, {int maxColors = 6}) {
  if (rgba.length < 4) return const <Color>[];

  const bucketCount = 48; // 7.5° per bucket
  final counts = List<int>.filled(bucketCount, 0);
  final sums = List<int>.filled(bucketCount * 3, 0);
  final pixelCount = rgba.length ~/ 4;
  final step = (pixelCount ~/ 40000).clamp(1, 1 << 20);

  for (var i = 0; i < pixelCount; i += step) {
    final offset = i * 4;
    if (rgba[offset + 3] < 200) continue;
    final r = rgba[offset];
    final g = rgba[offset + 1];
    final b = rgba[offset + 2];
    final hsl = HSLColor.fromColor(Color.fromARGB(255, r, g, b));
    if (hsl.saturation < 0.45) continue;
    if (hsl.lightness < 0.18 || hsl.lightness > 0.90) continue;
    final bucket = (hsl.hue / (360 / bucketCount)).floor() % bucketCount;
    counts[bucket]++;
    sums[bucket * 3] += r;
    sums[bucket * 3 + 1] += g;
    sums[bucket * 3 + 2] += b;
  }

  final order = List<int>.generate(bucketCount, (index) => index)
    ..sort((a, b) => counts[b].compareTo(counts[a]));

  final picked = <Color>[];
  final pickedHues = <double>[];
  for (final bucket in order) {
    final n = counts[bucket];
    if (n < 8) break;
    final color = Color.fromARGB(
      255,
      sums[bucket * 3] ~/ n,
      sums[bucket * 3 + 1] ~/ n,
      sums[bucket * 3 + 2] ~/ n,
    );
    final hue = HSLColor.fromColor(color).hue;
    bool hueNear(double a, double b) {
      final raw = (a - b).abs() % 360;
      return (raw > 180 ? 360 - raw : raw) < 30;
    }

    if (pickedHues.any((existing) => hueNear(existing, hue))) continue;
    picked.add(color);
    pickedHues.add(hue);
    if (picked.length == maxColors) break;
  }

  // No hue anywhere: keep the cover's own grey instead of inventing a colour.
  if (picked.isEmpty) {
    var sumR = 0;
    var sumG = 0;
    var sumB = 0;
    var count = 0;
    for (var i = 0; i < pixelCount; i += step) {
      final offset = i * 4;
      if (rgba[offset + 3] < 200) continue;
      final lightness = HSLColor.fromColor(Color.fromARGB(
              255, rgba[offset], rgba[offset + 1], rgba[offset + 2]))
          .lightness;
      // Wider than the hue pass: a white cover is still that cover's colour.
      if (lightness < 0.06 || lightness > 0.97) continue;
      sumR += rgba[offset];
      sumG += rgba[offset + 1];
      sumB += rgba[offset + 2];
      count++;
    }
    if (count > 0) {
      picked.add(
          Color.fromARGB(255, sumR ~/ count, sumG ~/ count, sumB ~/ count));
    }
  }
  return picked;
}
