
import 'lensguide_vision_platform_interface.dart';

class LensguideVision {
  Future<String?> getPlatformVersion() {
    return LensguideVisionPlatform.instance.getPlatformVersion();
  }
}
