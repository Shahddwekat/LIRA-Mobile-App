import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/models/live_reading.dart';
import '../../data/models/session_models.dart';
import '../../data/repositories/station_repository.dart';

class SessionState {
  const SessionState({
    this.status = SessionStatus.idle,
    this.connection = ConnectionStatus.connecting,
    this.config,
    this.latest,
    this.startedAt,
    this.summary,
    this.error,
  });

  final SessionStatus status;
  final ConnectionStatus connection;
  final SessionConfig? config;
  final LiveReading? latest;
  final DateTime? startedAt;
  final SessionSummary? summary;
  final String? error;

  bool get isActive =>
      status == SessionStatus.starting ||
      status == SessionStatus.running ||
      status == SessionStatus.stopping;

  bool get canStart => connection == ConnectionStatus.connected && !isActive;

  Duration get elapsed {
    if (startedAt == null) return Duration.zero;
    return (latest?.timestamp ?? startedAt!).difference(startedAt!);
  }

  SessionState copyWith({
    SessionStatus? status,
    ConnectionStatus? connection,
    LiveReading? latest,
    DateTime? startedAt,
    SessionSummary? summary,
    String? error,
  }) =>
      SessionState(
        status: status ?? this.status,
        connection: connection ?? this.connection,
        config: config,
        latest: latest ?? this.latest,
        startedAt: startedAt ?? this.startedAt,
        summary: summary ?? this.summary,
        error: error ?? this.error,
      );
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  late StationRepository _repo;
  StreamSubscription<ConnectionStatus>? _connSub;
  StreamSubscription<LiveReading>? _readingSub;
  final _buffer = <LiveReading>[];
  bool _motorWasActive = false;

  @override
  SessionState build() {
    _repo = ref.watch(stationRepositoryProvider);
    _connSub = _repo.connectionStatus.listen(_onConnection);
    ref.onDispose(() {
      _connSub?.cancel();
      _readingSub?.cancel();
    });
    return const SessionState();
  }

  Future<void> start(SessionConfig config) async {
    if (!state.canStart) return;
    _buffer.clear();
    _motorWasActive = false;
    state = SessionState(
      status: SessionStatus.starting,
      connection: state.connection,
      config: config,
    );
    try {
      _readingSub = _repo.readings.listen(_onReading);
      await _repo.startSession(config);
      if (state.status == SessionStatus.starting) {
        state = state.copyWith(status: SessionStatus.running, startedAt: DateTime.now());
      }
    } catch (e) {
      await _stopListening();
      state = state.copyWith(status: SessionStatus.error, error: 'Could not start session: $e');
    }
  }

  Future<void> stop() async {
    if (state.status != SessionStatus.running) return;
    state = state.copyWith(status: SessionStatus.stopping);
    await _repo.stopSession();
    await _stopListening();
    state = state.copyWith(status: SessionStatus.completed, summary: _buildSummary());
  }

  /// Always allowed. The command goes to the station before anything else.
  Future<void> estop() async {
    await _repo.estop();
    await _stopListening();
    state = state.copyWith(
      status: SessionStatus.estopped,
      summary: _buffer.isEmpty ? null : _buildSummary(),
    );
  }

  void reset() {
    if (state.isActive) return;
    _buffer.clear();
    state = SessionState(connection: state.connection);
  }

  void _onReading(LiveReading r) {
    if (state.status != SessionStatus.running) return;
    _buffer.add(r);
    state = state.copyWith(latest: r);

    if (r.motorState == MotorState.estopped) {
      // The station stopped itself, e.g. the physical e-stop was pressed.
      _stopListening();
      state = state.copyWith(status: SessionStatus.estopped, summary: _buildSummary());
    } else if (r.reps >= state.config!.targetReps) {
      stop();
    } else if (r.motorState != MotorState.idle) {
      _motorWasActive = true;
    } else if (_motorWasActive) {
      // The station went back to idle on its own (finished, lost link, or a fault).
      stop();
    }
  }

  void _onConnection(ConnectionStatus c) {
    state = state.copyWith(connection: c);
    if (c == ConnectionStatus.disconnected && state.isActive) {
      // The firmware must stop the motor on its own when the link drops.
      _stopListening();
      state = state.copyWith(
        status: SessionStatus.error,
        error: 'Connection to the station was lost. Session ended.',
        summary: _buffer.isEmpty ? null : _buildSummary(),
      );
    }
  }

  Future<void> _stopListening() async {
    await _readingSub?.cancel();
    _readingSub = null;
  }

  SessionSummary _buildSummary() {
    final startedAt = state.startedAt ?? DateTime.now();
    final sym = _buffer.map((r) => r.leftPct).whereType<double>().toList();
    return SessionSummary(
      id: startedAt.millisecondsSinceEpoch.toString(),
      startedAt: startedAt,
      duration: DateTime.now().difference(startedAt),
      reps: _buffer.isEmpty ? 0 : _buffer.last.reps,
      maxAngleDeg: _buffer.fold<double>(0, (m, r) => max(m, r.angleDeg)),
      peakForceN: _buffer.fold<double>(0, (m, r) => max(m, r.forceN)),
      avgLeftPct: sym.isEmpty ? null : sym.reduce((a, b) => a + b) / sym.length,
    );
  }
}