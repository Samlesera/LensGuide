# LensGuide 端侧摄影分析

连续相机帧、VIDEO 回放与指导接口见 [实时接入文档](LIVE.md)。以下说明针对原有单图入口。

Android API 28+。插件和示例使用 MediaPipe tasks-vision 1.5.0、CPU、IMAGE、单人。示例不申请相机权限。

## 在 Windows 复现

在 vision 目录启动 PowerShell。准备阶段需要联网、curl.exe 及 Windows 的 System.Drawing。
已验证 Flutter 3.50.4、Dart 3.14.4、Android SDK 36 和 Android Studio 自带 JBR 25。请将 Flutter bin 和 Android SDK platform-tools 加入当前终端的 PATH。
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


## LG-B-003 单图分析

运行 prepare.ps1 生成全部样例后重新构建。在“更多场景”中选择全身、远景、近景、高留白、暗光、逆光、强光或面部阴影。右上角开关可独立关闭各项结果，不重新触发模型。白色框是面部采样区，白线是估计头顶。手机角度只表示当前设备。

全身素材为 NASA Johnson Space Center 的 Gordon Cooper 肖像 S63-01755，[文件及美国公有领域说明](https://commons.wikimedia.org/wiki/File:Gordon_Cooper_posing_in_suit.jpg)。原图 SHA-256 为 945BB4FA5B4F0B9C2CE910190BB68B19BB3DFFF695A753F65884CAD8C6B7491F。
4、5 在灰色 640×640 画布缩放全身照。6、7 对 Collins 照片放大裁切或下移。8 至 11 分别叠加黑色、白底加暗人像、白色、局部黑色椭圆，均为人工光照测试。无人图为纯色。请勿将变换样例当作不同拍摄环境的真实照片。

用 Photo.analyze(frame, enabled: {Feature.size, Feature.head, Feature.light}) 复用姿态结果。关闭结果时仍保留原生 64×64 采样，便于随时切换。
规则见 lib/src/photo.dart。全身估算采用头顶到双踝中点的画高比例，其余合格人像使用双肩水平跨度占画宽的比例。两者不直接比较。头顶取双眼中点向上 0.8 倍眼肩垂直距离，负值表示估计越界。面部亮度仅在有效区域内估计，远景可能只返回全图判断。
竖屏设备角度流为 EventChannel('lensguide/roll')，单位度，正数左倾。无效姿态返回 null。应用暂停应取消订阅，恢复时再订阅。
集成测试日志 B3 各列为样例 ID、点数、是否全身、占比、大小、留白、留白分类、全图/面部/背景亮度、光照分类、原生采样、Dart 分析、detect 和总耗时（微秒）。总耗时从提交图片到 Dart 分类完成，不含素材读取和界面渲染。
