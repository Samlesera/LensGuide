import 'dart:async';

import 'composition.dart';
import 'messages.g.dart';
import 'photo.dart';

enum GuideMode { center, comprehensive }

enum GuideState { absent, unreliable, waiting, adjust, ready }

enum Move {
  none(''),
  left('请向左转动镜头'),
  right('请向右转动镜头'),
  ready('已居中，可以拍摄'),
  back('请后退一点'),
  near('请靠近人物'),
  up('稍抬镜头'),
  down('稍压低镜头'),
  clockwise('手机向右转正'),
  counter('手机向左转正'),
  dark('请增加环境光'),
  fill('请给面部补光'),
  reverse('逆光，请给人物补光'),
  exposure('请降低曝光');

  final String text;
  const Move(this.text);
}

class Advice {
  final GuideState state;
  final Move move;
  const Advice(this.state, [this.move = Move.none]);
  Map<String, String> toJson() => {
    'target': 'photographer',
    'direction': switch (move) {
      Move.left => 'left',
      Move.right => 'right',
      _ => 'none',
    },
    'message': move.text,
  };
}

class Guidance {
  static const stableMs = 500,
      gapMs = 350,
      graceMs = 180,
      margin = .015,
      jump = .20;
  final GuideMode mode;
  Guidance(this.mode);
  int? _last, _valid;
  int _since = 0;
  double? _x;
  Move? _pending;
  bool _center = false, _missed = false;
  void reset() {
    _last = null;
    _valid = null;
    _x = null;
    _pending = null;
    _center = false;
    _missed = false;
  }

  Advice update(int ms, Composition c, {Photo? photo, double? roll}) {
    if (ms < 0 || (_last != null && ms <= _last!)) {
      throw ArgumentError('timestamp');
    }
    if (_last != null && ms - _last! > gapMs) reset();
    _last = ms;
    final x = c.x;
    if (x == null) {
      // Never publish stale instructions. Only retain candidate age briefly.
      if (_valid == null || ms - _valid! > graceMs) reset();
      _last = ms;
      _missed = true;
      return Advice(
        c.position == Position.missing
            ? GuideState.absent
            : GuideState.unreliable,
      );
    }
    if (_x != null &&
        ((x - _x!).abs() > jump ||
            (_valid != null && ms - _valid! > (_missed ? graceMs : gapMs)))) {
      _pending = null;
      _center = false;
    }
    _missed = false;
    _valid = ms;
    _x = x;
    final band = _center ? margin : 0;
    _center = x >= Composition.lower - band && x <= Composition.upper + band;
    final action = pick(
      _center
          ? Move.ready
          : x < .5
          ? Move.left
          : Move.right,
      photo,
      roll,
    );
    if (action == null) {
      _pending = null;
      return const Advice(GuideState.unreliable);
    }
    if (action != _pending) {
      _pending = action;
      _since = ms;
    }
    if (ms - _since < stableMs) return const Advice(GuideState.waiting);
    return Advice(
      action == Move.ready ? GuideState.ready : GuideState.adjust,
      action,
    );
  }

  Move? pick(Move horizontal, Photo? p, double? roll) {
    if (mode == GuideMode.center) return horizontal;
    if (p?.space == Space.clipped) {
      return p?.scale == Scale.large ? Move.back : Move.up;
    }
    if (horizontal != Move.ready) return horizontal;
    if (p?.scale == Scale.large) return Move.back;
    if (p?.scale == Scale.small) return Move.near;
    if (p?.space == Space.tight) return Move.up;
    if (p?.space == Space.high) return Move.down;
    if (roll != null && roll.isFinite && roll.abs() > Rules.tolerance) {
      return roll > 0 ? Move.clockwise : Move.counter;
    }
    return switch (p?.light) {
      Light.dark => Move.dark,
      Light.subject => Move.fill,
      Light.glare => Move.exposure,
      Light.backlit => Move.reverse,
      Light.normal
          when p?.face != null &&
              p?.scale != null &&
              p?.space != null &&
              roll != null &&
              roll.isFinite =>
        Move.ready,
      _ => null,
    };
  }
}

class LiveResult {
  final PoseFrame frame;
  final int timestampMs, latencyUs;
  final Photo photo;
  final Advice advice;
  LiveResult(
    this.frame,
    this.timestampMs,
    this.latencyUs,
    this.photo,
    this.advice,
  );
}

class _Job {
  final CameraFrame input;
  final double? roll;
  final watch = Stopwatch()..start();
  final done = Completer<LiveResult?>();
  _Job(this.input, this.roll);
}

// One active owner per Flutter engine. The native video graph is serialized.
class LiveVision {
  static LiveVision? _owner;
  final _api = LensguideVisionPluginApi();
  final Guidance _guide;
  final void Function(int detectUs, int elapsedUs)? onTiming;
  LiveVision({GuideMode mode = GuideMode.center, this.onTiming})
    : _guide = Guidance(mode);
  static const maxAgeMs = 450, sceneDelta = 18;
  List<int>? _previous;
  static bool sceneChanged(List<int> previous, List<int> current) {
    if (previous.length != current.length || current.isEmpty) return true;
    var delta = 0;
    for (var i = 0; i < current.length; i++) {
      delta += (previous[i] - current[i]).abs();
    }
    return delta >= sceneDelta * current.length;
  }

  int _epoch = 0, _last = -1;
  int inputs = 0, dropped = 0, processed = 0;
  bool _running = false, _busy = false;
  _Job? _next;
  void start() {
    if (_owner != null && _owner != this) {
      throw StateError('Stop the previous session');
    }
    if (_running) return;
    _owner = this;
    _running = true;
    _last = -1;
    _previous = null;
    _guide.reset();
  }

  void resume() => start();
  Future<void> pause() async {
    if (!_running) return;
    _running = false;
    _epoch++;
    _guide.reset();
    if (_next != null) {
      _drop(_next!);
      _next = null;
    }
    await _api.closeVideo();
  }

  Future<void> stop() async {
    await pause();
    if (_owner == this && !_running) _owner = null;
  }

  void _drop(_Job job) {
    dropped++;
    job.done.complete(null);
  }

  Future<LiveResult?> submit(CameraFrame frame, {double? roll}) {
    inputs++;
    if (!_running ||
        frame.timestampMs <= _last ||
        frame.timestampMs < 0 ||
        frame.timestampMs > 9223372036854775) {
      dropped++;
      return Future.value(null);
    }
    _last = frame.timestampMs;
    final job = _Job(frame, roll);
    if (_busy) {
      if (_next != null) _drop(_next!);
      _next = job;
    } else {
      unawaited(_run(job));
    }
    return job.done.future;
  }

  Future<void> _run(_Job job) async {
    _busy = true;
    final epoch = _epoch, ms = job.input.timestampMs;
    try {
      final f = await _api.video(job.input);
      onTiming?.call(f.detectUs, job.watch.elapsedMicroseconds);
      if (epoch != _epoch ||
          job.watch.elapsedMilliseconds > maxAgeMs ||
          _last - ms > maxAgeMs) {
        _drop(job);
      } else {
        if (_previous != null && sceneChanged(_previous!, f.luma)) {
          _guide.reset();
        }
        _previous = f.luma.toList(growable: false);
        final photo = Photo.analyze(f);
        final advice = _guide.update(
          ms,
          Composition.from(f.points),
          photo: photo,
          roll: job.roll,
        );
        processed++;
        job.done.complete(
          LiveResult(f, ms, job.watch.elapsedMicroseconds, photo, advice),
        );
      }
    } catch (e, st) {
      if (epoch == _epoch) {
        _guide.reset();
        dropped++;
        job.done.completeError(e, st);
      } else {
        _drop(job);
      }
    } finally {
      _busy = false;
      final next = _next;
      _next = null;
      if (next != null) {
        if (next.watch.elapsedMilliseconds > maxAgeMs) {
          _drop(next);
        } else {
          unawaited(_run(next));
        }
      }
    }
  }
}
