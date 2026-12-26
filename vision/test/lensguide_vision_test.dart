import 'package:flutter_test/flutter_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';
import 'package:lensguide_vision/lensguide_vision_pigeon.dart';
import 'package:lensguide_vision/lensguide_vision_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockLensguideVisionPlatform
    with MockPlatformInterfaceMixin
    implements LensguideVisionPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final initialPlatform = LensguideVisionPlatform.instance;

  test('PigeonLensguideVision is the default instance', () {
    expect(initialPlatform, isInstanceOf<PigeonLensguideVision>());
  });

  test('getPlatformVersion', () async {
    LensguideVision lensguideVisionPlugin = LensguideVision();
    MockLensguideVisionPlatform fakePlatform = MockLensguideVisionPlatform();
    LensguideVisionPlatform.instance = fakePlatform;

    expect(await lensguideVisionPlugin.getPlatformVersion(), '42');
  });
}
