# LensGuide 端侧单图分析

Android API 28+。插件和示例使用 MediaPipe tasks-vision 1.5.0、CPU、IMAGE、单人。示例不申请相机权限。

## 在 Windows 复现

在 vision 目录启动 PowerShell。准备阶段需要联网及 Windows 的 System.Drawing。
`prepare.ps1` 在校验 SHA-256 后移动文件，已有文件通过校验时不下载。
请先启动 LensGuide_Pixel_8，用 flutter devices 核实设备编号。

```powershell
.\prepare.ps1
flutter pub get
# 修改 pigeon/messages.dart 后重新生成两端绑定
dart run pigeon --input pigeon/messages.dart
flutter analyze
flutter test
Set-Location example
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter test integration_test -d emulator-5554
flutter run -d emulator-5554
```

原生测试在 example/android 中运行 `.\gradlew.bat :lensguide_vision:testDebugUnitTest`，使用 Android Studio 自带 JBR。
部分 Windows 环境跨盘缓存失败，因此示例禁用 Kotlin 增量编译。
若 SDK Manager 将版本拆为两个包名，使用 Android CLI 执行 `android.exe sdk install 'ndk;28.2.13676358'`。

离线验证只断开模拟器网络，主机可继续获取构建依赖。记录原状态后运行
`adb shell cmd connectivity airplane-mode enable` 和 `adb shell svc wifi disable`。
在 `adb shell dumpsys connectivity` 确认没有默认网络后执行集成测试，完成后恢复原网络。
日志 LG002 各列为样本序号、图像点数、世界点数、肩中点 X/Y、方向、创建耗时和 detect 耗时（微秒）、提示。
创建耗时为 0 表示复用。计时不含图像解码、预览编码、通道和绘制。

## 资源与来源

- [Google Pose Landmarker Lite float16 v1](https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task)
  放在 android/src/main/assets，SHA-256 为 `59929E1D1EE95287735DDD833B19CF4AC46D29BC7AFDDBBF6753C459690D574A`。
- [NASA 宇航员 Eileen Collins 原图](https://raw.githubusercontent.com/scikit-image/scikit-image/v0.24.0/skimage/data/astronaut.png)
  来自 scikit-image v0.24.0，按[数据集说明](https://scikit-image.org/docs/stable/api/skimage.data.html#skimage.data.astronaut)属公有领域。
  SHA-256 为 `88431CD9653CCD539741B555FB0A46B61558B301D4110412B5BC28B5E3EA6CB5`。
- 哈希取自首次下载，作为后续一致性基准。脚本将 512×512 原图分别放在 800×512 深灰画布横坐标 0、170、288 处，第四张只保留底色。模型和图片均不提交，APK 内含模型及示例资源。不要提交私照、录屏或本地 evidence 目录。

## 调用约定

`await LensguideVision().analyze(bytes)` 接收编码图片。输入上限 20 MiB、1 亿像素，按 EXIF 方向解码并限制长边 1600。返回预览 PNG、宽高、原始 33 点及世界坐标，未检测到人时返回空列表。
图像 x/y 按预览宽高归一化，世界坐标以米为单位。visibility 和 presence 可空，保留模型原值。
示例按预览纵横比约束画布，低可靠点不画。调用 `Composition.from(frame.points).toJson()` 获得团队三字段结果。
双肩 11、12 的 x/y 须在 [0,1]，visibility 和 presence 均须在 [0.5,1]。中点 x 小于 0.45 向左，大于 0.55 向右，其余居中。无人或肩部不可靠时方向 none 且提示为空。
输入损坏时通过平台异常报告。推理由串行后台线程执行，调用方应等待上次完成后再送图。结束时调用实例的 release，下一次调用自动重建。当前接口仅用于静态图。

