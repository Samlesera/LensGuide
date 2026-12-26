# 给 A 的接入说明

后置、非镜像、竖屏、单人。A 持有 CameraController 和相机权限，B 不打开摄像头。Android API 28+。先按 README 执行 prepare.ps1。静态图仍用 LensguideVision.analyze。实时模式在同一 Flutter engine 内只允许一个 LiveVision 实例处于活动或暂停状态。

## Flutter camera 调用示例

以下代码放在 A 的应用，依赖 camera、lensguide_vision。控制器在初始化前选用 ImageFormatGroup.yuv420。调用方需提供当前预览参数和渲染函数。

```dart
import 'dart:async';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

final live = LiveVision(mode: GuideMode.center);
final clock = Stopwatch()..start();
Timer? expiry;

Future<void> feed(CameraImage image, int clockwise, Rect crop,
    void Function(Advice) show, {double? roll}) async {
  if (image.planes.length != 3 ||
      image.planes.any((p) => p.bytesPerPixel == null)) return;
  final input = CameraFrame(
    width: image.width, height: image.height,
    rotation: clockwise, timestampMs: clock.elapsedMilliseconds,
    left: crop.left, top: crop.top, right: crop.right, bottom: crop.bottom,
    planes: [for (final p in image.planes)
      YuvPlane(bytes: p.bytes, rowStride: p.bytesPerRow,
        pixelStride: p.bytesPerPixel!)],
  );
  try {
    final r = await live.submit(input, roll: roll);
    if (r == null) return; // 被替换、过期、暂停或时间戳无效
    expiry?.cancel();
    show(r.advice);
    expiry = Timer(Duration(milliseconds: LiveVision.maxAgeMs -
      (r.latencyUs ~/ 1000)), () => show(const Advice(GuideState.waiting)));
  } catch (_) {
    show(const Advice(GuideState.unreliable));
  }
}

// 初始化 controller 后：
// live.start();
// await controller.startImageStream((image) =>
//   unawaited(feed(image, 90, const Rect.fromLTRB(0,0,1,1), show)));
// 离开前：await controller.stopImageStream(); expiry?.cancel();
// await live.stop(); 再由 A 释放控制器。暂停时同样停流、取消计时并清空提示，
// await live.pause(); 恢复时 live.resume(); 再开流。按顺序 await，勿交叠切换。
```

## 坐标和时间

- 三平面 Y、U、V，8 位 YUV420，BT.601 视频范围。独立行/像素跨度均按字节，首字节即各自平面的有效起点。支持色度像素步长 1 或 2。暂不接受单平面 NV21、JPEG、BGRA。提交后直到 Future 完成不得修改缓冲区或元数据，若来源复用内存则先复制。
- rotation 为从原始帧到正立预览所需顺时针角度 0/90/180/270。90 只是示例。crop 是旋转后图像中实际可见矩形，左上原点，范围 0…1。例：正立 3:4 图填充 9:16 预览，左右各裁 12.5%，填 (0.125,0,0.875,1)。有留黑时用实际成像矩形绘制，避免二次裁剪。
- 原生按正立裁剪区域直接采样到长边不超过 640 的 Bitmap，输出 points 已对应可见画面，屏幕坐标为 (预览左 + x × 预览宽, 预览顶 + y × 预览高)，原始预测可越界。preview 为空。world 保留模型三维坐标。
- 时间戳用同一会话单调递增非负毫秒，尽量在捕获时取值。默认从提交起计时，无从推断提交前的滞留。始终仅一帧推理、一帧待处理。过期上限 450 ms。相机切换、旋转或预览裁剪突变时重启会话。Stats 计数为实例累计。
- GuideMode.center 只看居中，GuideMode.comprehensive 额外评估截顶、大小、留白、水平和光照。角度由 A 在当前相机取景时订阅 EventChannel('lensguide/roll')，正值左倾，暂停取消，过期、不可用或历史回放传 null。综合模式缺少可靠角度或其他必要证据时不会宣称全部适宜。切换模式先 await stop 再新建。
- r.advice.toJson() 仅含 target=photographer、direction、message。left/right 指摄影者向左/向右转镜头，使人物在画面中反向移动。其他动作均为 none 并保留中文提示，内部 move 区分动作；无人、不可靠和等待时为空消息。A 应清空旧箭头，不能把 none 当成可以拍摄。只在 GuideState.ready 时显示可拍。
- 待与 A 核对相机后端实际平面顺序、色彩范围、传感器安装角、预览 BoxFit/变焦、时间戳来源及动作枚举扩展。插件不修改公共协议。

## 验证
Example 标题栏播放图标打开回放。沿用 README 的 NASA 样例，启动时解码并转成 400 像素宽的三平面 I420 缓存。每 3 秒切换，80 ms 定时提交。与正式相机共用 submit。测试在 example 执行 flutter test integration_test/live_test.dart -d emulator-5554。测试每 2.5 秒换图，周期性以 8 ms 间隔施压，其余 65 ms，实际输入以日志为准。BENCH 为总毫秒、输入、有效、丢弃、错误、进程 RSS 字节序列；RAW 为 detect 和提交到原生返回的微秒，LIVE 最后一列含 Dart 分析。

## 稳定与决策参数

Guidance 使用输入时间。相同动作持续 500 ms 后发布；超过 350 ms 的断流、肩中点单次位移超过画宽 20%、相邻亮度网格平均绝对差达到 18 时清除历史。中心进入区为 45%–55%，已进入后容差扩至 43.5%–56.5%。无人或不可靠立即清空指导，最多保留 180 ms 候选计时。不同动作重新计时，换场后等待新证据。

综合模式依次处理可能截顶、横向偏移、大小、留白、水平、光照。截顶且过大先后退。只有全部必要信息可靠且无问题时才允许 ready。Photo 的指标是摄影估计，不能用于推断真实拍摄距离。单图模式继续按原始阈值，不使用多帧容差。

统计 onTiming(detectUs, elapsedUs) 包含已过期的原生返回，回调只用于轻量采样；请勿抛异常或执行阻塞操作。processed 仅统计及时发布的结果，dropped 包括替换、过期、无效及异常。分析频率不等于预览帧率。
