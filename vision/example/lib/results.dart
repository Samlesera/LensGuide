import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

class DeviceLevel extends StatefulWidget {
  const DeviceLevel({super.key});
  @override
  State<DeviceLevel> createState() => _DeviceLevelState();
}

class _DeviceLevelState extends State<DeviceLevel> with WidgetsBindingObserver {
  static const channel = EventChannel('lensguide/roll');
  Stream<dynamic>? stream;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    stream = channel.receiveBroadcastStream();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(
      () => stream = state == AppLifecycleState.resumed
          ? channel.receiveBroadcastStream()
          : null,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<dynamic>(
    stream: stream,
    builder: (context, s) {
      final angle = s.data as double?;
      final label = s.hasError
          ? '传感器不可用'
          : s.connectionState != ConnectionState.active
          ? '等待传感器'
          : angle == null
          ? '请竖直握稳'
          : switch (Rules.tilt(angle)) {
              Tilt.left => '左倾 · 向右转正',
              Tilt.right => '右倾 · 向左转正',
              Tilt.level => '水平',
            };
      return Text(
        '当前手机  ${angle?.abs().toStringAsFixed(1) ?? "—"}°  $label',
        style: const TextStyle(
          color: Color(0xff006c60),
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      );
    },
  );
}

class Results extends StatelessWidget {
  const Results(this.a, this.enabled, {super.key});
  final Photo a;
  final Set<Feature> enabled;
  String pct(double? v) =>
      v == null ? '未知' : '约 ${(v * 100).toStringAsFixed(1)}%';
  Widget line(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xff006c60),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (enabled.contains(Feature.size))
        line(
          '占比',
          a.scale == null
              ? '无法可靠估计'
              : '${a.full ? "身高" : "肩宽"} ${pct(a.ratio)} · ${switch (a.scale) {
                  Scale.small => "偏小，靠近",
                  Scale.large => "偏大，后退",
                  _ => "距离适宜",
                }}',
        ),
      if (enabled.contains(Feature.head))
        line(
          '留白',
          a.space == null
              ? '无法可靠估计'
              : '${pct(a.top)} · ${switch (a.space) {
                  Space.clipped => "可能截顶，上移镜头",
                  Space.tight => "偏少，稍抬镜头",
                  Space.high => a.scale == Scale.small ? "过多，靠近后再取景" : "过多，稍压低镜头",
                  _ => "头顶留白适宜",
                }}',
        ),
      if (enabled.contains(Feature.light))
        line('光照', switch (a.light) {
          Light.dark => '整体偏暗，增加环境光',
          Light.subject => '面部偏暗，正面补光',
          Light.backlit => '逆光风险，转向光源或补光',
          Light.glare => '过曝风险，降低曝光',
          Light.normal => a.face == null ? '全图正常，面部无法判断' : '光照基本正常',
          _ => '区域不足，无法判断',
        }),
    ],
  );
}
