import 'package:flutter/foundation.dart';

import 'lensguide_vision_platform_interface.dart';
import 'src/messages.g.dart';

/// An implementation of [LensguideVisionPlatform] that uses Pigeon, for
/// non-web platforms.
class PigeonLensguideVision extends LensguideVisionPlatform {
  /// Creates a new plugin implementation instance.
  PigeonLensguideVision({@visibleForTesting LensguideVisionPluginApi? api})
    : _hostApi = api ?? LensguideVisionPluginApi();

  final LensguideVisionPluginApi _hostApi;

  @override
  Future<String?> getPlatformVersion() async {
    return _hostApi.getPlatformVersion();
  }
}
