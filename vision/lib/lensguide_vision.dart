import 'dart:typed_data';

import 'lensguide_vision_platform_interface.dart';
import 'src/messages.g.dart';

export 'src/messages.g.dart' show PoseFrame, PosePoint, CameraFrame, YuvPlane;
export 'src/live.dart';
export 'src/composition.dart';
export 'src/photo.dart';

class LensguideVision {
  final _api = LensguideVisionPluginApi();

  Future<String?> getPlatformVersion() =>
      LensguideVisionPlatform.instance.getPlatformVersion();

  Future<PoseFrame> analyze(Uint8List bytes) => _api.analyze(bytes);
  Future<void> release() => _api.release();
}
