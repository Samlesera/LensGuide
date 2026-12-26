import 'messages.g.dart';

enum Position { left, center, right, missing, uncertain }

class Composition {
  static const lower = .45, upper = .55;
  final Position position;
  final double? x, y;
  const Composition._(this.position, [this.x, this.y]);

  static bool reliable(PosePoint p) =>
      p.x.isFinite &&
      p.y.isFinite &&
      p.x >= 0 &&
      p.x <= 1 &&
      p.y >= 0 &&
      p.y <= 1 &&
      [p.visibility, p.presence].every((v) => v != null && v >= .5 && v <= 1);

  factory Composition.from(List<PosePoint> points) {
    if (points.isEmpty) return const Composition._(Position.missing);
    if (points.length != 33) return const Composition._(Position.uncertain);
    return Composition.shoulders(points[11], points[12]);
  }

  factory Composition.shoulders(PosePoint left, PosePoint right) {
    if (!reliable(left) || !reliable(right)) {
      return const Composition._(Position.uncertain);
    }
    final x = (left.x + right.x) / 2;
    return Composition._(
      x < lower
          ? Position.left
          : x > upper
          ? Position.right
          : Position.center,
      x,
      (left.y + right.y) / 2,
    );
  }

  String get direction => switch (position) {
    Position.left => 'left',
    Position.right => 'right',
    _ => 'none',
  };
  String get message => switch (position) {
    Position.left => '请向左转动镜头',
    Position.right => '请向右转动镜头',
    Position.center => '已居中，可以拍摄',
    _ => '',
  };
  Map<String, String> toJson() => {
    'target': 'photographer',
    'direction': direction,
    'message': message,
  };
}
