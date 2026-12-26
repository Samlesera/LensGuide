import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';
import 'package:lensguide_vision_example/replay.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('video sequence, pressure and lifecycle', (tester) async {
    final samples = await Sample.load();
    final live = LiveVision(
      onTiming: (detect, total) => debugPrint('RAW $detect $total'),
    )..start();
    addTearDown(live.stop);
    final actions = <Move>{};
    final rss = <int>[];
    final clock = Stopwatch()..start();
    int last = -1, errors = 0;
    Future<void> feed(int ms) async {
      final s = samples[(ms ~/ 2500) % samples.length];
      try {
        final r = await live.submit(s.at(ms));
        if (r == null) return;
        if (r.frame.preview.isNotEmpty || r.timestampMs <= last) errors++;
        if (last >= 0 &&
            last ~/ 2500 != ms ~/ 2500 &&
            (s.id == 1 || s.id == 2) &&
            r.advice.move != Move.none) {
          errors++;
        }
        last = r.timestampMs;
        actions.add(r.advice.move);
        debugPrint(
          'LIVE $ms ${s.id} ${r.frame.points.length} ${r.advice.state.name} ${r.advice.move.name} ${r.photo.scale?.name} ${r.photo.light?.name} ${r.frame.detectUs} ${r.latencyUs}',
        );
      } catch (e) {
        errors++;
        debugPrint('LIVE_ERROR $e');
      }
    }

    int sampleAt = 0;
    Future<void>? tail;
    while (clock.elapsedMilliseconds < 61000) {
      final ms = clock.elapsedMilliseconds;
      if (ms >= sampleAt) {
        rss.add(ProcessInfo.currentRss);
        sampleAt += 5000;
      }
      tail = feed(ms);
      await Future<void>.delayed(
        Duration(milliseconds: ms % 10000 < 1500 ? 8 : 65),
      );
    }
    await tail;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    rss.add(ProcessInfo.currentRss);
    debugPrint(
      'BENCH ${clock.elapsedMilliseconds} ${live.inputs} ${live.processed} ${live.dropped} $errors $rss',
    );
    expect(errors, 0);
    expect(live.processed + live.dropped, live.inputs);
    expect(live.dropped, greaterThan(0));
    expect(actions, containsAll([Move.left, Move.right, Move.ready]));
    expect(await live.submit(samples.first.at(last)), isNull);
    expect(await live.submit(samples.first.at(-1)), isNull);
    final broken = samples.first.at(65000)..planes = [];
    await expectLater(live.submit(broken), throwsA(anything));
    final old = live.submit(samples.first.at(70000));
    await live.pause();
    expect(await old, isNull);
    expect(await live.submit(samples.first.at(1)), isNull);
    live.resume();
    await live.submit(samples.first.at(1));
    final rotated = samples[1].at(2)
      ..rotation = 90
      ..left = .25
      ..right = .75;
    Future<LiveResult> timely(CameraFrame frame) async {
      for (var attempt = 0; attempt < 10; attempt++) {
        final res = await live.submit(frame);
        if (res != null) return res;
        frame.timestampMs += 1;
      }
      throw StateError('No fresh frame after restart');
    }

    final r = await timely(rotated);
    expect(r.frame.width, 128);
    expect(r.frame.height, 400);
    await live.stop();
    live.start();
    await live.submit(samples.first.at(0));
    expect(
      (await timely(samples.first.at(1))).advice.state,
      GuideState.waiting,
    );
  });
}
