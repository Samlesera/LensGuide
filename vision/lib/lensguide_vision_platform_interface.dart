import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'lensguide_vision_pigeon.dart';

abstract class LensguideVisionPlatform extends PlatformInterface {
  /// Constructs a LensguideVisionPlatform.
  LensguideVisionPlatform() : super(token: _token);

  static final Object _token = Object();

  static LensguideVisionPlatform _instance = PigeonLensguideVision();

  /// The instance of [LensguideVisionPlatform] to use.
  ///
  /// Defaults to [PigeonLensguideVision].
  static LensguideVisionPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [LensguideVisionPlatform] when
  /// they register themselves.
  static set instance(LensguideVisionPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
