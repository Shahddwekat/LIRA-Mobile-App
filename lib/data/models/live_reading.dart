enum MotorState { idle, assisting, holding, estopped }

MotorState _motorStateFrom(String? s) =>
    MotorState.values.firstWhere((m) => m.name == s, orElse: () => MotorState.idle);

class LiveReading {
  const LiveReading({
    required this.timestamp,
    required this.angleDeg,
    required this.forceN,
    required this.fl,
    required this.fr,
    required this.bl,
    required this.br,
    required this.motorState,
    required this.targetDeg,
    required this.assistPct,
    required this.reps,
  });

  final DateTime timestamp;
  final double angleDeg;
  final double forceN;

  /// Corner loads in kg: front-left, front-right, back-left, back-right.
  final double fl, fr, bl, br;

  final MotorState motorState;
  final double targetDeg;
  final int assistPct;

  /// Repetitions counted by the station (source of truth).
  final int reps;

  /// Below this total (kg) nobody is standing on the platform.
  static const double minLoadKg = 5;

  double get totalLoad => fl + fr + bl + br;
  bool get hasLoad => totalLoad >= minLoadKg;

  // Always derived from the corners, so left + right is always 100.
  double? get leftPct => hasLoad ? (fl + bl) / totalLoad * 100 : null;
  double? get rightPct => hasLoad ? 100 - leftPct! : null;
  double? get frontPct => hasLoad ? (fl + fr) / totalLoad * 100 : null;
  double? get backPct => hasLoad ? 100 - frontPct! : null;

  factory LiveReading.fromJson(Map<String, dynamic> json) {
    final knee = json['knee'] as Map<String, dynamic>;
    final platform = json['platform'] as Map<String, dynamic>;
    final motor = json['motor'] as Map<String, dynamic>;
    final session = json['session'] as Map<String, dynamic>? ?? const {};
    double d(Object? v) => (v as num?)?.toDouble() ?? 0;

    return LiveReading(
      timestamp: DateTime.fromMillisecondsSinceEpoch(json['ts'] as int),
      angleDeg: d(knee['angle_deg']),
      forceN: d(knee['force_n']),
      fl: d(platform['fl']),
      fr: d(platform['fr']),
      bl: d(platform['bl']),
      br: d(platform['br']),
      motorState: _motorStateFrom(motor['state'] as String?),
      targetDeg: d(motor['target_deg']),
      assistPct: (motor['assist_pct'] as num?)?.toInt() ?? 0,
      reps: (session['reps'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'ts': timestamp.millisecondsSinceEpoch,
        'knee': {'angle_deg': angleDeg, 'force_n': forceN},
        'platform': {'fl': fl, 'fr': fr, 'bl': bl, 'br': br},
        'motor': {'state': motorState.name, 'target_deg': targetDeg, 'assist_pct': assistPct},
        'session': {'reps': reps},
      };
}