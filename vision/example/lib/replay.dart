import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

// Decode once, never encode or decode inside the live loop.
class Sample {
  final int id, w, h;
  final List<YuvPlane> planes;
  Sample(this.id, this.w, this.h, this.planes);
  CameraFrame at(int ms) => CameraFrame(
    width: w,
    height: h,
    rotation: 0,
    timestampMs: ms,
    planes: planes,
    left: 0,
    top: 0,
    right: 1,
    bottom: 1,
  );
  static Future<List<Sample>> load() async {
    final list = <Sample>[];
    for (final id in [0, 1, 2, 3, 4, 5, 8, 9]) {
      final codec = await ui.instantiateImageCodec(
        Uint8List.sublistView(await rootBundle.load('assets/$id.png')),
        targetWidth: 400,
      );
      final image = (await codec.getNextFrame()).image;
      final w = image.width, h = image.height;
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      image.dispose();
      codec.dispose();
      list.add(
        await compute(convert, (id, w, h, Uint8List.sublistView(bytes))),
      );
    }
    return list;
  }

  static Sample convert((int, int, int, Uint8List) data) {
    final (id, w, h, rgba) = data;
    final y = Uint8List(w * h),
        u = Uint8List(w * h ~/ 4),
        v = Uint8List(w * h ~/ 4);
    for (int i = 0; i < w * h; i++) {
      final r = rgba[i * 4], g = rgba[i * 4 + 1], b = rgba[i * 4 + 2];
      y[i] = 16 + ((66 * r + 129 * g + 25 * b + 128) >> 8);
      if (i.isEven && (i ~/ w).isEven) {
        final j = (i ~/ w ~/ 2) * (w ~/ 2) + (i % w) ~/ 2;
        u[j] = 128 + ((-38 * r - 74 * g + 112 * b + 128) >> 8);
        v[j] = 128 + ((112 * r - 94 * g - 18 * b + 128) >> 8);
      }
    }
    return Sample(id, w, h, [
      for (final p in [y, u, v])
        YuvPlane(bytes: p, rowStride: p == y ? w : w ~/ 2, pixelStride: 1),
    ]);
  }
}
