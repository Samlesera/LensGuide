import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

import 'overlay.dart';
import 'replay.dart';

class LivePage extends StatefulWidget {
  const LivePage({super.key});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with WidgetsBindingObserver {
  LiveVision live = LiveVision();
  List<Sample> samples = [];
  final clock = Stopwatch();
  Timer? timer;
  LiveResult? result;
  int id = 0, epoch = 0;
  bool comprehensive = false, changing = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    try {
      samples = await Sample.load();
      if (mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        play();
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  void play() {
    if (timer != null || samples.isEmpty || changing) return;
    live.start();
    clock.start();
    timer = Timer.periodic(const Duration(milliseconds: 80), (_) => tick());
    setState(() {});
  }

  Future<void> tick() async {
    final token = epoch;
    final ms = clock.elapsedMilliseconds;
    final s = samples[(ms ~/ 3000) % samples.length];
    if (s.id != id ||
        (result != null && ms - result!.timestampMs > LiveVision.maxAgeMs)) {
      setState(() {
        id = s.id;
        result = null;
      });
    }
    try {
      final r = await live.submit(s.at(ms));
      if (!mounted || token != epoch || s.id != id || r == null) return;
      setState(() {
        result = r;
        id = s.id;
        error = null;
      });
    } catch (e) {
      if (mounted && token == epoch) {
        setState(() {
          result = null;
          error = e.toString();
        });
      }
    }
  }

  void pause() {
    epoch++;
    timer?.cancel();
    timer = null;
    clock.stop();
    result = null;
    unawaited(live.pause());
    setState(() {});
  }

  Future<void> change(bool value) async {
    if (changing) return;
    changing = true;
    pause();
    await live.stop();
    if (!mounted) return;
    comprehensive = value;
    live = LiveVision(mode: value ? GuideMode.comprehensive : GuideMode.center);
    clock.reset();
    changing = false;
    play();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && timer != null) pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    epoch++;
    timer?.cancel();
    unawaited(live.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    final action = r?.advice.move ?? Move.none;
    final state = r?.advice.state;
    final status = timer == null
        ? '已暂停'
        : switch (state) {
            GuideState.absent => '未检测到人物',
            GuideState.unreliable => '信息不足',
            GuideState.adjust => '需要调整',
            GuideState.ready => '构图适宜',
            _ => '等待稳定',
          };
    final fps = live.processed * 1000 / (clock.elapsedMilliseconds + 1);
    return Scaffold(
      appBar: AppBar(title: const Text('实时指导 · 本地回放')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Text(
                  comprehensive ? '综合指导' : '基础居中',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                const Text('综合模式'),
                Switch(
                  value: comprehensive,
                  onChanged: samples.isEmpty ? null : change,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: const Color(0xff11262b),
                child: SizedBox(
                  height: MediaQuery.sizeOf(context).height * .39,
                  child: Center(
                    child: samples.isEmpty || error != null
                        ? Text(
                            error ?? '正在准备回放素材',
                            style: const TextStyle(color: Colors.white),
                          )
                        : AspectRatio(
                            aspectRatio: id < 4 ? 800 / 512 : 1,
                            child: ClipRect(
                              child: CustomPaint(
                                foregroundPainter: r == null
                                    ? null
                                    : Skeleton(r.frame, r.photo),
                                child: Image.asset(
                                  'assets/$id.png',
                                  fit: BoxFit.fill,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xff005c53),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    switch (action) {
                      Move.left => Icons.arrow_back,
                      Move.right => Icons.arrow_forward,
                      Move.ready => Icons.check_circle_outline,
                      _ => Icons.center_focus_strong,
                    },
                    color: Colors.white,
                    size: 34,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          status,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        Text(
                          action == Move.none ? '—' : action.text,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '推理  ${r == null ? "—" : (r.frame.detectUs / 1000).toStringAsFixed(1)} ms     分析  ${fps.toStringAsFixed(1)} Hz     丢帧  ${live.dropped} / ${live.inputs}',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: samples.isEmpty || changing
                  ? null
                  : timer == null
                  ? play
                  : pause,
              icon: Icon(timer == null ? Icons.play_arrow : Icons.pause),
              label: Text(timer == null ? '继续回放' : '暂停回放'),
            ),
            const SizedBox(height: 8),
            const Text(
              'NASA 授权素材 · 每 3 秒切换场景\n回放没有拍摄时的设备角度，综合模式不推断水平。',
              style: TextStyle(fontSize: 12, color: Colors.blueGrey),
            ),
          ],
        ),
      ),
    );
  }
}
