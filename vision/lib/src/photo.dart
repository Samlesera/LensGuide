import 'dart:ui';

import 'composition.dart';
import 'messages.g.dart';

enum Feature { size, head, light, level }

enum Scale { small, good, large }

enum Space { clipped, tight, good, high }

enum Light { dark, subject, glare, backlit, normal, uncertain }

enum Tilt { left, level, right }

abstract final class Rules {
  static const fullMin = .55,
      fullMax = .94,
      shoulderMin = .22,
      shoulderMax = .50;
  static const headMin = .035, headMax = .18, headFactor = .80;
  static const dim = 65,
      subjectDim = 88,
      bright = 165,
      difference = 60,
      white = 240,
      clip = .20,
      tolerance = 2;
  static Scale size(double v, bool full) => v < (full ? fullMin : shoulderMin)
      ? Scale.small
      : v > (full ? fullMax : shoulderMax)
      ? Scale.large
      : Scale.good;
  static Space space(double v) => v < 0
      ? Space.clipped
      : v < headMin
      ? Space.tight
      : v > headMax
      ? Space.high
      : Space.good;
  static Tilt tilt(double v) => v.abs() <= tolerance
      ? Tilt.level
      : v > 0
      ? Tilt.left
      : Tilt.right;
  static Light light(double mean, double clipped, double? face, double? bg) {
    if (face != null &&
        face < subjectDim &&
        bg != null &&
        bg >= bright &&
        bg - face >= difference) {
      return Light.backlit;
    }
    if (clipped >= clip) return Light.glare;
    if (mean < dim) return Light.dark;
    if (face != null && face < subjectDim) {
      if (bg == null) return Light.uncertain;
      return Light.subject;
    }
    return Light.normal;
  }
}

class Photo {
  final bool full;
  final double? ratio, top, mean, face, background;
  final Light? light;
  final Rect? region;
  final int elapsedUs;
  Scale? get scale => ratio == null ? null : Rules.size(ratio!, full);
  Space? get space => top == null ? null : Rules.space(top!);
  const Photo._(
    this.full,
    this.ratio,
    this.top,
    this.mean,
    this.face,
    this.background,
    this.light,
    this.region,
    this.elapsedUs,
  );

  factory Photo.analyze(
    PoseFrame f, {
    Set<Feature> enabled = const {Feature.size, Feature.head, Feature.light},
  }) {
    final clock = Stopwatch()..start();
    final p = f.points;
    bool ok(int i) => p.length == 33 && Composition.reliable(p[i]);
    double mid(int a, int b) => (p[a].y + p[b].y) / 2;
    double? ratio, top, mean, face, bg;
    Rect? region;
    Light? light;
    bool full = false;
    if (ok(11) && ok(12)) {
      final sy = mid(11, 12), span = (p[11].x - p[12].x).abs();
      final height = span * f.width / f.height;
      if (span > .04 && (p[11].y - p[12].y).abs() < height * .65) {
        if (ok(2) && ok(5) && ok(0)) {
          final ey = mid(2, 5), ex = (p[2].x + p[5].x) / 2, d = sy - ey;
          if (d > height * .20 &&
              d < height * 1.25 &&
              p[0].y >= ey - .1 * d &&
              p[0].y < sy) {
            top = ey - Rules.headFactor * d;
            region = Rect.fromCenter(
              center: Offset(ex, ey + .14 * d),
              width: span * .32,
              height: d * .62,
            ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
          }
        }
        full =
            top != null &&
            [23, 24, 25, 26, 27, 28].every(ok) &&
            sy < mid(23, 24) &&
            mid(23, 24) < mid(25, 26) &&
            mid(25, 26) < mid(27, 28);
        if (enabled.contains(Feature.size)) {
          if (full) {
            ratio = mid(27, 28) - top;
          } else if (region != null) {
            ratio = span;
          }
        }
      }
    }
    if (enabled.contains(Feature.light) && f.luma.length == 4096) {
      int sum = 0, white = 0, a = 0, n = 0, b = 0, m = 0;
      for (int i = 0; i < 4096; i++) {
        final v = f.luma[i], x = (i % 64 + .5) / 64, y = (i ~/ 64 + .5) / 64;
        sum += v;
        if (v >= Rules.white) white++;
        if (region != null) {
          if (region.contains(Offset(x, y))) {
            a += v;
            n++;
          } else if ((x - region.center.dx).abs() >
              (p[11].x - p[12].x).abs() * .72) {
            b += v;
            m++;
          }
        }
      }
      mean = sum / 4096;
      if (n >= 8) face = a / n;
      if (m >= 256) bg = b / m;
      light = Rules.light(mean, white / 4096, face, bg);
    }
    return Photo._(
      full,
      ratio,
      enabled.contains(Feature.head) ? top : null,
      mean,
      face,
      bg,
      light,
      enabled.contains(Feature.light) ? region : null,
      clock.elapsedMicroseconds,
    );
  }
}
