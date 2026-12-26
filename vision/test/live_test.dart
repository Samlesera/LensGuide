import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensguide_vision/lensguide_vision.dart';

Composition at(double x) {
  final p = PosePoint(x: x, y: .4, z: 0, presence: 1, visibility: 1);
  return Composition.shoulders(p, p);
}

void main() {
  late Guidance g;
  setUp(() => g = Guidance(GuideMode.center));
  test('gradual center cancels old arrow immediately', () {
    for (final t in [0, 200, 499]) {
      expect(g.update(t, at(.25)).move, Move.none);
    }
    expect(g.update(500, at(.39)).move, Move.left);
    expect(g.update(600, at(.45)).state, GuideState.waiting);
    g.update(900, at(.49));
    expect(g.update(1100, at(.5)).move, Move.ready);
  });
  test('jitter and reversal', () {
    g.update(0, at(.46));
    g.update(240, at(.444));
    expect(g.update(510, at(.451)).move, Move.ready);
    g.update(610, at(.22));
    g.update(860, at(.21));
    expect(g.update(1110, at(.22)).move, Move.left);
    expect(g.update(1120, at(.78)).move, Move.none);
    g.update(1400, at(.8));
    expect(g.update(1620, at(.8)).move, Move.right);
  });
  test('occlusion, departure, invalid and gap', () {
    for (final ms in [0, 250, 500]) {
      g.update(ms, at(.5));
    }
    expect(g.update(550, Composition.from([])).toJson()['message'], '');
    expect(g.update(650, at(.5)).move, Move.ready);
    g.update(950, Composition.from([]));
    expect(g.update(1000, at(.5)).move, Move.none);
    expect(g.update(1700, at(.5)).move, Move.none);
    expect(() => g.update(1700, at(.5)), throwsArgumentError);
    expect(() => g.update(900, at(.5)), throwsArgumentError);
  });
  test('unknown cannot approve, extra actions preserve contract', () {
    final smart = Guidance(GuideMode.comprehensive);
    expect(smart.pick(Move.ready, null, null), isNull);
    expect(smart.pick(Move.right, null, 10), Move.right);
    expect(smart.pick(Move.ready, null, 10), Move.clockwise);
    expect(
      const Advice(GuideState.adjust, Move.back).toJson()['direction'],
      'none',
    );
  });

  test('competing crop, pan, tilt and exposure suggestions', () {
    final pts = List.generate(
      33,
      (_) => PosePoint(x: .5, y: .15, z: 0, visibility: 1, presence: 1),
    );
    pts[11]
      ..x = .2
      ..y = .5;
    pts[12]
      ..x = .8
      ..y = .5;
    final f = PoseFrame(
      width: 400,
      height: 400,
      preview: Uint8List(0),
      points: pts,
      world: [],
      initUs: 0,
      detectUs: 0,
      luma: Uint8List(4096),
      sampleUs: 0,
    );
    final smart = Guidance(GuideMode.comprehensive);
    expect(smart.pick(Move.left, Photo.analyze(f), 10), Move.back);
    for (final i in [0, 2, 5]) {
      pts[i].y = .3;
    }
    pts[11].x = .3;
    pts[12].x = .7;
    expect(smart.pick(Move.ready, Photo.analyze(f), 0), Move.dark);
    expect(smart.pick(Move.ready, Photo.analyze(f), -8), Move.counter);
    f.luma.fillRange(0, 4096, 130);
    expect(smart.pick(Move.ready, Photo.analyze(f), null), isNull);
    expect(smart.pick(Move.ready, Photo.analyze(f), 0), Move.ready);
  });
  test('photometric cut resets, small changes do not', () {
    expect(LiveVision.sceneChanged([0, 100], [40, 80]), isTrue);
    expect(LiveVision.sceneChanged([0, 100], [5, 95]), isFalse);
  });
}
