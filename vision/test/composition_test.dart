import 'package:flutter_test/flutter_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

void main() {
  PosePoint point(double x, {double? visibility = 1, double? presence = 1}) =>
      PosePoint(x: x, y: .3, z: 0, visibility: visibility, presence: presence);
  for (final (x, value) in [
    (.44999, Position.left),
    (.45, Position.center),
    (.55, Position.center),
    (.55001, Position.right),
  ]) {
    test(
      'boundary $x',
      () => expect(Composition.shoulders(point(x), point(x)).position, value),
    );
  }
  test('midpoint and public contract', () {
    final result = Composition.shoulders(point(.4), point(.8));
    expect(result.x, closeTo(.6, 1e-9));
    expect(result.toJson(), {
      'target': 'photographer',
      'direction': 'right',
      'message': '请向右转动镜头',
    });
  });
  test('unreliable shoulders suppress guidance', () {
    for (final p in [
      point(.3, visibility: .49),
      point(.3, presence: .49),
      point(.3, visibility: null),
      point(double.nan),
      point(1.1),
    ]) {
      final c = Composition.shoulders(point(.3), p);
      expect(c.direction, 'none');
      expect(c.message, '');
      expect(c.x, isNull);
    }
  });
  test('empty or incomplete', () {
    expect(Composition.from([]).position, Position.missing);
    expect(Composition.from([]).message, '');
    expect(Composition.from([point(.1)]).position, Position.uncertain);
  });
}
