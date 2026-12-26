import 'live_page.dart';
import 'results.dart';

import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:lensguide_vision/lensguide_vision.dart';
import 'package:material_ui/material_ui.dart';

import 'overlay.dart';

void main() => runApp(const MyApp());

const ink = Color(0xff132c30), teal = Color(0xff006c60);

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: teal),
      scaffoldBackgroundColor: const Color(0xfff3f6f5),
    ),
    home: const Studio(),
  );
}

class Studio extends StatefulWidget {
  const Studio({super.key});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  final api = LensguideVision();
  PoseFrame? frame;
  Photo? photo;
  final enabled = Feature.values.toSet();
  int selected = 1;
  Uint8List? input;
  bool busy = false, overlay = true;
  String? error;
  int? init;
  @override
  void initState() {
    super.initState();
    run(1);
  }

  @override
  void dispose() {
    unawaited(api.release());
    super.dispose();
  }

  Future<void> run(int index, {bool retry = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final Uint8List bytes;
      if (retry && input != null) {
        bytes = input!;
      } else if (index < 0) {
        final file = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: '图片', mimeTypes: ['image/*']),
          ],
        );
        if (file == null) return;
        if (await file.length() > 20 * 1024 * 1024) {
          throw const FormatException();
        }
        bytes = await file.readAsBytes();
      } else {
        bytes = Uint8List.sublistView(
          await rootBundle.load('assets/$index.png'),
        );
      }
      if (!mounted) return;
      input = bytes;
      selected = index;
      final result = await api.analyze(bytes);
      if (!mounted) return;
      frame = result;
      photo = Photo.analyze(result, enabled: enabled);
      if (result.initUs > 0) init = result.initUs;
      overlay = true;
    } catch (e) {
      debugPrint('Analysis failed: $e');
      frame = null;
      input = null;
      selected = -1;
      error = '分析失败，请检查模型文件或选择 20 MB 以内的有效图片';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget metric(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xff536d70)),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
      ],
    ),
  );
  String ms(int us) => (us / 1000).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final f = frame;
    final c = Composition.from(f?.points ?? []);
    final title = switch (c.position) {
      Position.left => '人物偏左',
      Position.right => '人物偏右',
      Position.center => '人物居中',
      Position.missing => '未检测到人物',
      Position.uncertain => '肩部不可靠',
    };
    const names = [
      '偏左',
      '居中',
      '偏右',
      '无人',
      '全身',
      '远景',
      '近景',
      '高留白',
      '暗光',
      '逆光',
      '强光',
      '面部阴影',
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          children: [
            Row(
              children: [
                const Icon(Icons.center_focus_strong, color: teal, size: 30),
                const SizedBox(width: 8),
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'LensGuide',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 23,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '实时指导',
                  icon: const Icon(Icons.play_circle_outline),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const LivePage()),
                  ),
                ),
                PopupMenuButton<Feature>(
                  icon: const Icon(Icons.tune),
                  tooltip: '分析开关',
                  onSelected: (v) => setState(() {
                    if (!enabled.remove(v)) enabled.add(v);
                    if (frame != null) {
                      photo = Photo.analyze(frame!, enabled: enabled);
                    }
                  }),
                  itemBuilder: (_) => [
                    for (final v in Feature.values)
                      CheckedPopupMenuItem(
                        value: v,
                        checked: enabled.contains(v),
                        child: Text(['人物占比', '头顶留白', '光照', '当前手机水平'][v.index]),
                      ),
                  ],
                ),
                TextButton.icon(
                  onPressed: busy ? null : () => run(-1),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('本地图片'),
                ),
              ],
            ),
            Row(
              children: [
                if (enabled.contains(Feature.level))
                  const Expanded(child: DeviceLevel())
                else
                  const Spacer(),
                TextButton(
                  onPressed: f == null || busy
                      ? null
                      : () => setState(() => overlay = !overlay),
                  child: Text(overlay ? '查看原图' : '显示骨骼'),
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: ink,
                child: busy || f == null
                    ? AspectRatio(
                        aspectRatio: 800 / 512,
                        child: Center(
                          child: busy
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  error ?? '',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                        ),
                      )
                    : ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * .36,
                        ),
                        child: Center(
                          heightFactor: 1,
                          child: AspectRatio(
                            aspectRatio: f.width / f.height,
                            child: ClipRect(
                              child: CustomPaint(
                                foregroundPainter: overlay
                                    ? Skeleton(f, photo)
                                    : null,
                                child: Image.memory(
                                  f.preview,
                                  fit: BoxFit.fill,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '● 双肩    ◉ 肩中点    ┆ 中心线    □ 面部    ─ 估计头顶',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xff536d70), fontSize: 12),
            ),
            const SizedBox(height: 18),
            if (!busy && f != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(switch (c.direction) {
                          'left' => Icons.arrow_back,
                          'right' => Icons.arrow_forward,
                          _ =>
                            c.x == null
                                ? Icons.person_off_outlined
                                : Icons.check_circle_outline,
                        }, color: teal),
                        const SizedBox(width: 8),
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 19,
                            color: teal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${f.points.length} 个关键点',
                          style: const TextStyle(color: teal),
                        ),
                      ],
                    ),
                    if (c.message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Text(
                          c.message,
                          style: const TextStyle(fontSize: 16, color: ink),
                        ),
                      ),
                    if (photo != null) Results(photo!, enabled),
                    const Divider(height: 16),
                    Row(
                      children: [
                        metric('肩中点 X', c.x?.toStringAsFixed(4) ?? '—'),
                        metric('肩中点 Y', c.y?.toStringAsFixed(4) ?? '—'),
                        metric('推理 / ms', ms(f.detectUs)),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Text('测试样例'),
                const Spacer(),
                PopupMenuButton<int>(
                  onSelected: (i) => run(i),
                  enabled: !busy,
                  itemBuilder: (_) => [
                    for (int i = 4; i < 12; i++)
                      PopupMenuItem(value: i, child: Text(names[i])),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      '${selected >= 4 ? names[selected] : "更多场景"}  ▾',
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                for (int i = 0; i < 4; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: selected == i ? teal : Colors.white,
                          foregroundColor: selected == i ? Colors.white : ink,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: busy ? null : () => run(i),
                        child: Text(names[i]),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: busy || input == null
                  ? null
                  : () => run(selected, retry: true),
              icon: const Icon(Icons.refresh),
              label: const Text('重新分析'),
            ),
            const SizedBox(height: 12),
            Text(
              'POSE LITE   /   CPU   ·   本地推理   ·   初始化 ${init == null ? "—" : ms(init!)} ms',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xff536d70)),
            ),
          ],
        ),
      ),
    );
  }
}
