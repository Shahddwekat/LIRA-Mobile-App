import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/live_reading.dart';
import '../models/session_models.dart';
import 'station_repository.dart';

/// Real station: the ESP32-S3 over Wi-Fi (WebSocket on port 81).
///
/// Messages from the ESP:
///   {"type":"reading", "knee":{...}, "platform":{...}, "motor":{...}, "session":{...}}
///   {"type":"ack","cmd":"start"}   {"type":"error","message":"..."}
/// Messages to the ESP:
///   {"cmd":"start","config":{...}}  {"cmd":"stop"}  {"cmd":"estop"}  {"cmd":"tare"}  {"cmd":"ping"}
///
/// The app pings every second. If the ESP hears nothing for 3 s it stops the motor.
class EspStationRepository implements StationRepository {
  EspStationRepository({required this.host, this.port = 81}) {
    _connect();
  }

  final String host;
  final int port;

  final _readingsCtrl = StreamController<LiveReading>.broadcast();
  final _statusCtrl = StreamController<ConnectionStatus>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  ConnectionStatus _status = ConnectionStatus.connecting;
  bool _disposed = false;
  int _retry = 0;

  Completer<void>? _pendingStart;

  Uri get uri => Uri.parse('ws://$host:$port');

  @override
  Stream<ConnectionStatus> get connectionStatus async* {
    yield _status;
    yield* _statusCtrl.stream;
  }

  @override
  Stream<LiveReading> get readings => _readingsCtrl.stream;

  void _setStatus(ConnectionStatus s) {
    if (_status == s || _disposed) return;
    _status = s;
    _statusCtrl.add(s);
  }

  bool _connecting = false;

  Future<void> _connect() async {
    if (_disposed || _connecting || _channel != null) return;
    _connecting = true;
    try {
      await _tryConnect();
    } finally {
      _connecting = false;
    }
  }

  Future<void> _tryConnect() async {
    _setStatus(ConnectionStatus.connecting);
    WebSocketChannel? ch;
    try {
      ch = WebSocketChannel.connect(uri);
      await ch.ready.timeout(const Duration(seconds: 6));
      if (_disposed) {
        ch.sink.close();
        return;
      }
      _channel = ch;
      _retry = 0;
      _sub = ch.stream.listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
      _pingTimer = Timer.periodic(const Duration(seconds: 1), (_) => _send({'cmd': 'ping'}));
      _setStatus(ConnectionStatus.connected);
    } catch (_) {
      // Close this attempt too, or it may still open later and take one of the
      // station's 5 connection places without ever being used.
      try {
        ch?.sink.close();
      } catch (_) {}
      _onClosed();
    }
  }

  void _onClosed() {
    _pingTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _pendingStart?.completeError(StateError('Station disconnected'));
    _pendingStart = null;
    if (_disposed) return;
    _setStatus(ConnectionStatus.disconnected);
    // Try again: 1 s, 2 s, 4 s ... up to 8 s.
    final wait = Duration(seconds: 1 << _retry.clamp(0, 3));
    _retry++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(wait, _connect);
  }

  void _onMessage(dynamic raw) {
    if (raw is! String) return;
    Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['type']) {
      case 'reading':
        _setStatus(ConnectionStatus.connected);
        // The ESP has no real clock: stamp it with the time we received it.
        m['ts'] = DateTime.now().millisecondsSinceEpoch;
        try {
          _readingsCtrl.add(LiveReading.fromJson(m));
        } catch (_) {}
      case 'ack':
        if (m['cmd'] == 'start') {
          _pendingStart?.complete();
          _pendingStart = null;
        }
      case 'error':
        _pendingStart?.completeError(StationError(m['message']?.toString() ?? 'error'));
        _pendingStart = null;
    }
  }

  void _send(Map<String, dynamic> msg) {
    _channel?.sink.add(jsonEncode(msg));
  }

  @override
  Future<void> startSession(SessionConfig config) async {
    if (_status != ConnectionStatus.connected) throw StateError('Station not connected');
    _pendingStart = Completer<void>();
    _send({'cmd': 'start', 'config': config.toJson()});
    await _pendingStart!.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => throw StationError('no_answer'),
    );
  }

  @override
  Future<void> stopSession() async => _send({'cmd': 'stop'});

  @override
  Future<void> estop() async {
    // Send it more than once; it must arrive.
    for (var i = 0; i < 3; i++) {
      _send({'cmd': 'estop'});
    }
  }

  @override
  Future<void> tare() async => _send({'cmd': 'tare'});

  @override
  void dispose() {
    _disposed = true;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _readingsCtrl.close();
    _statusCtrl.close();
  }
}

class StationError implements Exception {
  StationError(this.code);

  /// bad_config | motor_not_responding | no_answer | ...
  final String code;

  @override
  String toString() => code;
}
