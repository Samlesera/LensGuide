import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensguide_vision_example/main.dart';

void main() {
  testWidgets('sample selection and local actions', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    for (final label in ['偏左', '居中', '偏右', '无人', '本地图片', '重新分析']) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
