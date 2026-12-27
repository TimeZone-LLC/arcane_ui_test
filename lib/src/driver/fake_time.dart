import 'dart:async';
import 'dart:collection';

/// Time that stands still until a test moves it. Whatever starts in [zone]
/// gets its timers and microtasks from here.
final class FakeTime {
  /// A timer that starts itself anew without a wait would never let go.
  static const int _limit = 100000;

  late final Zone zone = Zone.current.fork(
    specification: ZoneSpecification(
      scheduleMicrotask: (_, _, _, void Function() task) => _tasks.add(task),
      createTimer: (_, _, _, Duration wait, void Function() ring) =>
          _start(wait, (_) => ring(), repeats: false),
      createPeriodicTimer: (
        _,
        _,
        _,
        Duration wait,
        void Function(Timer) ring,
      ) => _start(wait, ring, repeats: true),
    ),
  );

  final Queue<void Function()> _tasks = Queue<void Function()>();
  final List<_FakeTimer> _timers = [];
  int _started = 0;

  Duration get now => _now;
  Duration _now = Duration.zero;

  /// The timers that still wait.
  int get waiting => _timers.length;

  Timer _start(
    Duration wait,
    void Function(Timer) ring, {
    required bool repeats,
  }) {
    final Duration step = wait.isNegative ? Duration.zero : wait;
    final _FakeTimer timer = _FakeTimer(
      this,
      ring,
      _now + step,
      ++_started,
      repeats ? step : null,
    );
    _timers.add(timer);
    return timer;
  }

  /// Runs the microtasks and returns whether there were any.
  bool runTasks() {
    if (_tasks.isEmpty) return false;
    int count = 0;
    while (_tasks.isNotEmpty) {
      if (++count > _limit) throw StateError('A microtask never ends');
      zone.runGuarded(_tasks.removeFirst());
    }
    return true;
  }

  _FakeTimer? _next(Duration end) {
    _FakeTimer? next;
    for (final _FakeTimer timer in _timers) {
      if (timer.due > end) continue;
      if (next == null || timer.isBefore(next)) next = timer;
    }
    return next;
  }

  /// Moves on by [step], with [settle] after each timer on the way.
  void elapse(Duration step, void Function() settle) {
    final Duration end = _now + step;
    int count = 0;
    settle();
    for (_FakeTimer? timer = _next(end); timer != null; timer = _next(end)) {
      if (++count > _limit) throw StateError('A timer starts itself for ever');
      if (timer.due > _now) _now = timer.due;
      zone.runGuarded(timer.ring);
      settle();
    }
    _now = end;
  }
}

final class _FakeTimer implements Timer {
  final FakeTime _time;
  final void Function(Timer) _ring;
  final int _number;
  final Duration? _period;
  Duration due;
  int _tick = 0;
  _FakeTimer(this._time, this._ring, this.due, this._number, this._period);

  bool isBefore(_FakeTimer other) =>
      due < other.due || due == other.due && _number < other._number;

  void ring() {
    _tick++;
    if (_period case final Duration period) {
      due += period;
    } else {
      cancel();
    }
    _ring(this);
  }

  @override
  int get tick => _tick;
  @override
  bool get isActive => _time._timers.contains(this);
  @override
  void cancel() => _time._timers.remove(this);
}
