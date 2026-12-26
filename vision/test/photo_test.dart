import 'package:flutter_test/flutter_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

void main() {
  test('full and shoulder ranges', () {
    for (final full in [true, false]) {
      final low = full ? 0.55 : .22, high = full ? 0.94 : .50;
      expect(Rules.size(low - .001, full), Scale.small);
      expect(Rules.size(low, full), Scale.good);
      expect(Rules.size(high, full), Scale.good);
      expect(Rules.size(high + .001, full), Scale.large);
    }
  });
  test('headroom limits', () {
    expect(Rules.space(-.01), Space.clipped);
    expect(Rules.space(0), Space.tight);
    expect(Rules.space(.035), Space.good);
    expect(Rules.space(.18), Space.good);
    expect(Rules.space(.181), Space.high);
  });
  test('portrait level tolerance', () {
    expect(Rules.tilt(-2), Tilt.level);
    expect(Rules.tilt(2), Tilt.level);
    expect(Rules.tilt(2.1), Tilt.left);
    expect(Rules.tilt(-2.1), Tilt.right);
  });
  test('bright background and dark face take priority', () {
    expect(Rules.light(170, .4, 70, 190), Light.backlit);
    expect(Rules.light(170, .4, 120, 190), Light.glare);
    expect(Rules.light(110, 0, 87, 140), Light.subject);
    expect(Rules.light(110, 0, 88, 180), Light.normal);
    expect(Rules.light(110, 0, 70, null), Light.uncertain);
  });
  test('no face and global exposure limits', () {
    expect(Rules.light(64, 0, null, null), Light.dark);
    expect(Rules.light(65, 0, null, null), Light.normal);
    expect(Rules.light(130, .2, null, null), Light.glare);
  });
}
