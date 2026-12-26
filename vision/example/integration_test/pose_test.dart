import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('offline CPU: cold, repeated, corrupt and reopen', (
    tester,
  ) async {
    final api = LensguideVision();
    addTearDown(api.release);
    final samples = await Future.wait([
      for (int i = 0; i < 4; i++) rootBundle.load('assets/$i.png'),
    ]);
    final expected = [
      Position.left,
      Position.center,
      Position.right,
      Position.missing,
    ];
    final actual = <Position>[];
    for (final i in [0, 1, 2, 3, 3, 2, 1, 0, 0, 1, 2, 3]) {
      final f = await api.analyze(Uint8List.sublistView(samples[i]));
      final c = Composition.from(f.points);
      debugPrint(
        'LG002 $i ${f.points.length} ${f.world.length} ${c.x} ${c.y} ${c.direction} ${f.initUs} ${f.detectUs} ${c.message}',
      );
      expect(f.world.length, f.points.length);
      expect(f.initUs, actual.isEmpty ? greaterThan(0) : equals(0));
      actual.add(c.position);
    }
    for (final data in [
      Uint8List(0),
      Uint8List.fromList([1, 2, 3]),
    ]) {
      await expectLater(api.analyze(data), throwsA(isA<PlatformException>()));
    }
    await api.release();
    final reopened = await api.analyze(Uint8List.sublistView(samples[1]));
    expect(reopened.initUs, greaterThan(0));
    expect(reopened.points, hasLength(33));
    expect(actual, [...expected, ...expected.reversed, ...expected]);
  });
}
