import 'package:pigeon/pigeon.dart';

// This file is where you define the interface between Dart code and host
// platform code. After editing this file, run
//   dart run pigeon --input pigeon/messages.dart
// to re-generate all of the output files.
//
// If you add new platforms to your plugin, add the corresponding output
// options in the PigeonOptions below.
//
// To learn more about Pigeon, see https://pub.dev/packages/pigeon.

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'lensguide_vision',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/com/lensguide/lensguide_vision/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.lensguide.lensguide_vision'),
  ),
)
@HostApi()
abstract class LensguideVisionPluginApi {
  /// Returns the system version of the host platform.
  String getPlatformVersion();

  @async
  PoseFrame analyze(Uint8List bytes);
  @async
  void release();
  @async
  PoseFrame video(CameraFrame frame);
  @async
  void closeVideo();
}

class PosePoint {
  late double x;
  late double y;
  late double z;
  double? visibility;
  double? presence;
}

class PoseFrame {
  late Uint8List preview;
  late int width;
  late int height;
  late List<PosePoint> points;
  late List<PosePoint> world;
  late int initUs;
  late int detectUs;
  late Uint8List luma;
  late int sampleUs;
}

class YuvPlane {
  late Uint8List bytes;
  late int rowStride;
  late int pixelStride;
}

class CameraFrame {
  late int width;
  late int height;
  late int rotation;
  late int timestampMs;
  late List<YuvPlane> planes;
  late double left;
  late double top;
  late double right;
  late double bottom;
}
