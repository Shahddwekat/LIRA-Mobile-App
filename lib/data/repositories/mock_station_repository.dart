import 'dart:async';
import 'dart:math';

import '../models/live_reading.dart';
import '../models/session_models.dart';
import 'station_repository.dart';

class MockStationRepository implements StationRepository {
  MockStationRepository({this.simulateDropouts = false, this.bodyMassKg = 77}) {
    _connectTimer = Timer(const Duration(milliseconds: 800),
        () => _setStatus(ConnectionStatus.connected));
  }

  final bool simulateDropouts;
  final double bodyMassKg;

  static const _tick = Duration(milliseconds: 50); // 20 Hz
  static const _repPeriodS = 6.0; // one repetition every 6 s

  final _rng = Random();
  final _readingsCtrl = StreamController<LiveReading>.broadcast();
  final _statusCtrl = StreamController<ConnectionStatus>.broadcast();

  ConnectionStatus _status = ConnectionStatus.connecting;
  Timer? _connectTimer;
  Timer? _timer;
  SessionConfig? _config;
  DateTime? _startedAt;
  int _reps = 0;
  bool _atTop = false;
  double _drift = 0;

  @override
  Stream<ConnectionStatus> get connectionStatus async* {
    yield _status; // late listeners still get the current state
    yield* _statusCtrl.stream;
  }

  @override
  Stream<LiveReading> get readings => _readingsCtrl.stream;

  @override
  Future<void> startSession(SessionConfig config) async {
    if (_status != ConnectionStatus.connected) {
      throw StateError('Station not connected');
    }
    await Future<void>.delayed(const Duration(milliseconds: 300)); // fake latency
    _config = config;
    _startedAt = DateTime.now();
    _reps = 0;
    _atTop = false;
    _timer?.cancel();
    _timer = Timer.periodic(_tick, (_) => _emit());
  }

  @override
  Future<void> stopSession() async => _halt();

  @override
  Future<void> estop() async => _halt();

  void _emit() {
    final c = _config!;
    final t = DateTime.now().difference(_startedAt!).inMilliseconds / 1000;
    final phase = (1 - cos(2 * pi * t / _repPeriodS)) / 2; // 0 → 1 → 0

    // Count a rep at the top, with hysteresis so noise can't double-count.
    if (!_atTop && phase > 0.97) {
      _atTop = true;
      _reps++;
    } else if (_atTop && phase < 0.5) {
      _atTop = false;
    }

    _drift = (_drift + _noise(0.01)).clamp(-0.12, 0.12);
    final left = bodyMassKg * (0.5 + _drift);
    final right = bodyMassKg - left;
    const front = 0.52;

    _readingsCtrl.add(LiveReading(
      timestamp: DateTime.now(),
      angleDeg: c.romMinDeg + (c.romMaxDeg - c.romMinDeg) * phase + _noise(0.5),
      forceN: max(0.0, 30 + 120 * phase + _noise(6)),
      fl: left * front + _noise(0.3),
      bl: left * (1 - front) + _noise(0.3),
      fr: right * front + _noise(0.3),
      br: right * (1 - front) + _noise(0.3),
      motorState: MotorState.assisting,
      targetDeg: c.romMaxDeg,
      assistPct: c.assistPct,
      reps: _reps,
    ));

    // About one dropout every 2 minutes at 20 Hz.
    if (simulateDropouts && _rng.nextDouble() < 1 / 2400) _dropout();
  }

  void _dropout() {
    _halt();
    _setStatus(ConnectionStatus.disconnected);
    Timer(const Duration(seconds: 3), () => _setStatus(ConnectionStatus.connected));
  }

  void _halt() {
    _timer?.cancel();
    _timer = null;
  }

  void _setStatus(ConnectionStatus s) {
    _status = s;
    if (!_statusCtrl.isClosed) _statusCtrl.add(s);
  }

  double _noise(double amp) => (_rng.nextDouble() * 2 - 1) * amp;

  @override
  void dispose() {
    _connectTimer?.cancel();
    _halt();
    _readingsCtrl.close();
    _statusCtrl.close();
  }
}