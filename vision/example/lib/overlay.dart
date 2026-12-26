import 'package:material_ui/material_ui.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

class Skeleton extends CustomPainter {
  Skeleton(this.frame, this.photo);
  final Photo? photo;
  final PoseFrame frame;
  static const bones = [
    (0, 1),
    (1, 2),
    (2, 3),
    (3, 7),
    (0, 4),
    (4, 5),
    (5, 6),
    (6, 8),
    (9, 10),
    (11, 12),
    (11, 13),
    (13, 15),
    (15, 17),
    (15, 19),
    (15, 21),
    (17, 19),
    (12, 14),
    (14, 16),
    (16, 18),
    (16, 20),
    (16, 22),
    (18, 20),
    (11, 23),
    (12, 24),
    (23, 24),
    (23, 25),
    (25, 27),
    (27, 29),
    (29, 31),
    (27, 31),
    (24, 26),
    (26, 28),
    (28, 30),
    (30, 32),
    (28, 32),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final pen = Paint()..color = const Color(0x3435ffcf);
    canvas.drawRect(
      Rect.fromLTRB(w * Composition.lower, 0, w * Composition.upper, h),
      pen,
    );
    pen
      ..strokeWidth = 1
      ..color = Colors.white70;
    for (double y = 0; y < h; y += 9) {
      canvas.drawLine(Offset(w / 2, y), Offset(w / 2, y + 5), pen);
    }
    final area = photo?.region;
    final top = photo?.top;
    pen
      ..style = PaintingStyle.stroke
      ..color = Colors.white70;
    if (area != null) {
      canvas.drawRect(
        Rect.fromLTRB(
          area.left * w,
          area.top * h,
          area.right * w,
          area.bottom * h,
        ),
        pen,
      );
    }
    if (top != null && top > 0) {
      canvas.drawLine(Offset(0, top * h), Offset(w, top * h), pen);
    }
    pen.style = PaintingStyle.fill;
    final p = frame.points;
    if (p.length != 33) return;
    Offset at(int i) => Offset(p[i].x * w, p[i].y * h);
    bool valid(int i) => Composition.reliable(p[i]);
    const mint = Color(0xff52ffdc), gold = Color(0xffffce45);
    for (final (a, b) in bones) {
      if (!valid(a) || !valid(b)) continue;
      canvas.drawLine(
        at(a),
        at(b),
        pen
          ..color = Colors.black45
          ..strokeWidth = 3.5,
      );
      canvas.drawLine(
        at(a),
        at(b),
        pen
          ..color = a == 11 && b == 12 ? gold : mint
          ..strokeWidth = 1.8,
      );
    }
    void dot(Offset pos, double radius, Color color) {
      canvas.drawCircle(pos, radius + 1.3, pen..color = Colors.black87);
      canvas.drawCircle(pos, radius, pen..color = color);
    }

    for (int i = 0; i < p.length; i++) {
      if (!valid(i)) continue;
      final shoulder = i == 11 || i == 12;
      dot(
        at(i),
        shoulder
            ? 5
            : i < 11
            ? 1.6
            : 3,
        shoulder ? gold : mint,
      );
    }
    if (valid(11) && valid(12)) {
      final mid = (at(11) + at(12)) / 2;
      dot(mid, 6, Colors.white);
      dot(mid, 2.6, const Color(0xffe44538));
    }
  }

  @override
  bool shouldRepaint(Skeleton oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.photo != photo;
}
