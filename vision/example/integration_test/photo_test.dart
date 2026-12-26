import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('photo metrics on real CPU output', (tester) async {
    final api = LensguideVision();
    addTearDown(api.release);
    for (final i in [1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 4, 1]) {
      final bytes = Uint8List.sublistView(
        await rootBundle.load('assets/$i.png'),
      );
      final sw = Stopwatch()..start();
      final f = await api.analyze(bytes);
      final a = Photo.analyze(f);
      final us = sw.elapsedMicroseconds;
      String v(double? x) => x?.toStringAsFixed(3) ?? '-';
      debugPrint(
        'B3 $i ${f.points.length} ${a.full} ${v(a.ratio)} ${a.scale} ${v(a.top)} ${a.space} ${v(a.mean)} ${v(a.face)} ${v(a.background)} ${a.light} ${f.sampleUs} ${a.elapsedUs} ${f.detectUs} $us',
      );
      expect(f.luma, hasLength(4096));
      const lighting = {
        1: Light.normal,
        3: Light.dark,
        4: Light.normal,
        8: Light.dark,
        9: Light.backlit,
        10: Light.glare,
        11: Light.subject,
      };
      if (lighting.containsKey(i)) expect(a.light, lighting[i]);
      if (i == 4) {
        expect((a.full, a.scale, a.space), (true, Scale.good, Space.good));
      }
      if (i == 5) {
        expect((a.full, a.scale, a.space), (true, Scale.small, Space.high));
      }
      if (i == 6) expect((a.scale, a.space), (Scale.large, Space.clipped));
      if (i == 7) expect(a.space, Space.high);
      if (i == 8) expect(a.space, Space.tight);
      for (final key in [Feature.size, Feature.head, Feature.light]) {
        final one = Photo.analyze(f, enabled: {key});
        expect(one.ratio, key == Feature.size ? a.ratio : null);
        expect(one.top, key == Feature.head ? a.top : null);
        expect(one.light, key == Feature.light ? a.light : null);
      }
      if (i == 3) {
        expect(a.top, isNull);
        expect(a.ratio, isNull);
      }
      if (i == 4) expect(f.points, hasLength(33));
    }
  });
}
