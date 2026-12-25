import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// What the camera program on the laptop reports (10 times a second).
class CameraStatus {
  const CameraStatus({
    this.connected = false,
    this.camera = false,
    this.person = false,
    this.active = false,
    this.exercise,
    this.reps = 0,
    this.holdS = 0,
    this.bestHoldS = 0,
    this.kneeDeg,
    this.hipDeg,
    this.feedback,
  });

  /// The app is connected to the camera program.
  final bool connected;

  /// The program can read frames from the USB camera.
  final bool camera;

  /// A person (the tracked leg) is visible.
  final bool person;

  /// An exercise is being tracked.
  final bool active;
  final String? exercise;
  final int reps;
  final double holdS;
  final double bestHoldS;
  final double? kneeDeg;
  final double? hipDeg;

  /// Short code, e.g. go_down, good, not_deep_enough (text in core/l10n.dart).
  final String? feedback;

  factory CameraStatus.fromJson(Map<String, dynamic> j) {
    double? d(Object? v) => (v as num?)?.toDouble();
    return CameraStatus(
      connected: true,
      camera: j['camera'] == true,
      person: j['person'] == true,
      active: j['active'] == true,
      exercise: j['exercise'] as String?,
      reps: (j['reps'] as num?)?.toInt() ?? 0,
      holdS: d(j['hold_s']) ?? 0,
      bestHoldS: d(j['best_hold_s']) ?? 0,
      kneeDeg: d(j['knee_deg']),
      hipDeg: d(j['hip_deg']),
      feedback: j['feedback'] as String?,
    );
  }
}

/// Link to lira_camera.py running on the same laptop (ws://localhost:8765).
/// Reconnects by itself, so the program can be started before or after the app.
class CameraRepository {
  CameraRepository({this.url = 'ws://localhost:8765'}) {
    _connect();
  }

  final String url;
  final _ctrl = StreamController<CameraStatus>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry;
  Timer? _ping;
  bool _disposed = false;
  CameraStatus _last = const CameraStatus();

  Stream<CameraStatus> get status async* {
    yield _last;
    yield* _ctrl.stream;
  }

  void _emit(CameraStatus s) {
    _last = s;
    if (!_disposed) _ctrl.add(s);
  }

  Future<void> _connect() async {
    if (_disposed) return;
    WebSocketChannel? ch;
    try {
      ch = WebSocketChannel.connect(Uri.parse(url));
      await ch.ready.timeout(const Duration(seconds: 3));
      if (_disposed) {
        ch.sink.close();
        return;
      }
      _channel = ch;
      _sub = ch.stream.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final m = jsonDecode(raw) as Map<String, dynamic>;
            if (m['type'] == 'status') _emit(CameraStatus.fromJson(m));
          } catch (_) {}
        },
        onDone: _closed,
        onError: (_) => _closed(),
      );
      _ping = Timer.periodic(const Duration(seconds: 2), (_) => _send({'cmd': 'ping'}));
    } catch (_) {
      try {
        ch?.sink.close();
      } catch (_) {}
      _closed();
    }
  }

  void _closed() {
    _ping?.cancel();
    _sub?.cancel();
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    if (_disposed) return;
    _emit(const CameraStatus());
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), _connect);
  }

  void _send(Map<String, dynamic> m) => _channel?.sink.add(jsonEncode(m));

  /// exercise: full_stand | squat | sit_to_stand | seated.  side: L | R | none (injured leg).
  void startExercise(String exercise, String side) => _send({'cmd': 'start', 'exercise': exercise, 'side': side});

  void stopExercise() => _send({'cmd': 'stop'});

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _ping?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _ctrl.close();
  }
}
