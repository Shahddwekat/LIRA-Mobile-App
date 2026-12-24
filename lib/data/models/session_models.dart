enum ConnectionStatus { connecting, connected, disconnected }

enum SessionStatus { idle, starting, running, stopping, completed, estopped, error }

class SessionConfig {
  const SessionConfig({
    required this.romMinDeg,
    required this.romMaxDeg,
    required this.assistPct,
    required this.targetReps,
    this.leftPct,
    this.rightPct,
    this.injuredLeg,
    this.speedDegS = 8,
  });

  final double romMinDeg;
  final double romMaxDeg;
  final int assistPct;
  final int targetReps;

  /// Weight split measured on the platform before the motor starts.
  /// The ESP uses it to decide how the motor moves.
  final double? leftPct;
  final double? rightPct;

  /// 'L', 'R' or 'none'.
  final String? injuredLeg;

  /// Motor speed in degrees per second.
  final double speedDegS;

  Map<String, dynamic> toJson() => {
        'rom_min': romMinDeg,
        'rom_max': romMaxDeg,
        'assist_pct': assistPct,
        'target_reps': targetReps,
        'speed_deg_s': speedDegS,
        if (leftPct != null) 'left_pct': double.parse(leftPct!.toStringAsFixed(1)),
        if (rightPct != null) 'right_pct': double.parse(rightPct!.toStringAsFixed(1)),
        if (injuredLeg != null) 'injured_leg': injuredLeg,
      };

  factory SessionConfig.fromJson(Map<String, dynamic> j) => SessionConfig(
        romMinDeg: (j['rom_min'] as num).toDouble(),
        romMaxDeg: (j['rom_max'] as num).toDouble(),
        assistPct: (j['assist_pct'] as num).toInt(),
        targetReps: (j['target_reps'] as num).toInt(),
        leftPct: (j['left_pct'] as num?)?.toDouble(),
        rightPct: (j['right_pct'] as num?)?.toDouble(),
        injuredLeg: j['injured_leg'] as String?,
        speedDegS: (j['speed_deg_s'] as num?)?.toDouble() ?? 8,
      );
}

class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.startedAt,
    required this.duration,
    required this.reps,
    required this.maxAngleDeg,
    required this.peakForceN,
    this.avgLeftPct,
  });

  final String id;
  final DateTime startedAt;
  final Duration duration;
  final int reps;
  final double maxAngleDeg;
  final double peakForceN;

  /// Average left-side weight share; null if nobody stood on the platform.
  final double? avgLeftPct;

  Map<String, dynamic> toJson() => {
        'id': id,
        'started_at': startedAt.toIso8601String(),
        'duration_s': duration.inSeconds,
        'reps': reps,
        'max_angle_deg': maxAngleDeg,
        'peak_force_n': peakForceN,
        'avg_left_pct': avgLeftPct,
      };
}