import 'package:cloud_firestore/cloud_firestore.dart';

enum InjuredLeg { left, right, none }

extension InjuredLegX on InjuredLeg {
  String get code => switch (this) { InjuredLeg.left => 'L', InjuredLeg.right => 'R', InjuredLeg.none => 'none' };

  static InjuredLeg fromCode(String? c) => switch (c) {
        'L' => InjuredLeg.left,
        'R' => InjuredLeg.right,
        _ => InjuredLeg.none,
      };
}

/// Codes stored in Firestore. Their Arabic/English labels live in core/l10n.dart.
class InjuryCodes {
  /// How the injury happened.
  static const causes = ['sport', 'fall', 'accident', 'other'];

  /// ACL graft used in the surgery.
  static const grafts = ['hamstring', 'patellar', 'quadriceps', 'allograft', 'other'];

  /// Injuries that came with the ACL tear.
  static const associated = ['meniscus_medial', 'meniscus_lateral', 'mcl', 'lcl', 'pcl', 'cartilage'];

  /// Rehab phases 1–5.
  static const phases = [1, 2, 3, 4, 5];
}

/// Motor settings for this patient, chosen by the therapist.
class MotorPlan {
  const MotorPlan({this.minDeg = 10, this.maxDeg = 60, this.reps = 10, this.speedDegS = 8});

  final int minDeg;
  final int maxDeg;
  final int reps;
  final int speedDegS;

  static const limitMin = 0;
  static const limitMax = 120;
  static const speedMax = 20;

  MotorPlan copyWith({int? minDeg, int? maxDeg, int? reps, int? speedDegS}) => MotorPlan(
        minDeg: minDeg ?? this.minDeg,
        maxDeg: maxDeg ?? this.maxDeg,
        reps: reps ?? this.reps,
        speedDegS: speedDegS ?? this.speedDegS,
      );

  Map<String, dynamic> toMap() => {'minDeg': minDeg, 'maxDeg': maxDeg, 'reps': reps, 'speedDegS': speedDegS};

  factory MotorPlan.fromMap(Object? m) {
    if (m is! Map) return const MotorPlan();
    int g(String k, int d) => (m[k] as num?)?.toInt() ?? d;
    return MotorPlan(minDeg: g('minDeg', 10), maxDeg: g('maxDeg', 60), reps: g('reps', 10), speedDegS: g('speedDegS', 8));
  }
}

/// Stored in patients/{patientId} (same id as the patient's login uid).
/// Only the therapist can change it; the patient can read it.
class Patient {
  const Patient({
    required this.id,
    required this.name,
    required this.username,
    required this.therapistId,
    required this.therapistName,
    this.injuredLeg = InjuredLeg.none,
    this.targetPct = 50,
    this.tolerancePct = 5,
    this.age,
    this.phone,
    this.injuryDate,
    this.injuryCause,
    this.surgeryDate,
    this.graftType,
    this.associatedInjuries = const [],
    this.notes = '',
    this.active = true,
    this.phase,
    this.lastFlexion,
    this.lastPain,
    this.lastProgressAt,
    this.createdAt,
    this.updatedAt,
    this.motor = const MotorPlan(),
  });

  final String id;
  final String name;
  final String username;
  final String therapistId;
  final String therapistName;

  // ---- platform plan ----
  final InjuredLeg injuredLeg;

  /// Target % of body weight on the injured leg (20–50).
  final int targetPct;

  /// Allowed ± around the target (5 or 10).
  final int tolerancePct;

  // ---- personal ----
  final int? age;
  final String? phone;

  // ---- injury & surgery ----
  final DateTime? injuryDate;

  /// One of InjuryCodes.causes.
  final String? injuryCause;
  final DateTime? surgeryDate;

  /// One of InjuryCodes.grafts.
  final String? graftType;

  /// Any of InjuryCodes.associated.
  final List<String> associatedInjuries;

  /// Restrictions and medical notes (free text).
  final String notes;

  /// false = archived (hidden from the main list, can't be deleted).
  final bool active;

  // ---- copy of the latest progress entry (written with each entry) ----
  final int? phase;
  final int? lastFlexion;
  final int? lastPain;
  final DateTime? lastProgressAt;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Motor range, reps and speed for the station session.
  final MotorPlan motor;

  /// Target expressed as the LEFT foot % (what the platform measures).
  int get targetLeftPct => switch (injuredLeg) {
        InjuredLeg.left => targetPct,
        InjuredLeg.right => 100 - targetPct,
        InjuredLeg.none => 50,
      };

  /// Weeks since surgery, if the date is known.
  int? get weeksSinceSurgery =>
      surgeryDate == null ? null : DateTime.now().difference(surgeryDate!).inDays ~/ 7;

  factory Patient.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    DateTime? ts(Object? v) => v is Timestamp ? v.toDate() : null;
    int? i(Object? v) => (v as num?)?.toInt();
    return Patient(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      username: (d['username'] as String?) ?? '',
      therapistId: (d['therapistId'] as String?) ?? '',
      therapistName: (d['therapistName'] as String?) ?? '',
      injuredLeg: InjuredLegX.fromCode(d['injuredLeg'] as String?),
      targetPct: i(d['targetPct']) ?? 50,
      tolerancePct: i(d['tolerancePct']) ?? 5,
      age: i(d['age']),
      phone: d['phone'] as String?,
      injuryDate: ts(d['injuryDate']),
      injuryCause: d['injuryCause'] as String?,
      surgeryDate: ts(d['surgeryDate']),
      graftType: d['graftType'] as String?,
      associatedInjuries: ((d['associatedInjuries'] as List?) ?? const []).whereType<String>().toList(),
      notes: (d['notes'] as String?) ?? '',
      active: (d['active'] as bool?) ?? true,
      phase: i(d['phase']),
      lastFlexion: i(d['lastFlexion']),
      lastPain: i(d['lastPain']),
      lastProgressAt: ts(d['lastProgressAt']),
      createdAt: ts(d['createdAt']),
      updatedAt: ts(d['updatedAt']),
      motor: MotorPlan.fromMap(d['motor']),
    );
  }

  /// Fields the therapist edits in the add/edit steps.
  /// (id, username, therapist, progress copy and timestamps are handled separately.)
  Map<String, dynamic> editableFields() {
    Timestamp? t(DateTime? d) => d == null ? null : Timestamp.fromDate(d);
    return {
      'name': name,
      'injuredLeg': injuredLeg.code,
      'targetPct': injuredLeg == InjuredLeg.none ? 50 : targetPct,
      'tolerancePct': tolerancePct,
      'age': age,
      'phone': phone,
      'injuryDate': t(injuryDate),
      'injuryCause': injuryCause,
      'surgeryDate': t(surgeryDate),
      'graftType': graftType,
      'associatedInjuries': associatedInjuries,
      'notes': notes,
      'active': active,
    };
  }
}
