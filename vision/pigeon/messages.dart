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
