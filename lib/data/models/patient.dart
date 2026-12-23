import 'package:cloud_firestore/cloud_firestore.dart';

enum InjuredLeg { left, right, none }

extension InjuredLegX on InjuredLeg {
  String get code => switch (this) { InjuredLeg.left => 'L', InjuredLeg.right => 'R', InjuredLeg.none => 'none' };

  String get labelAr => switch (this) {
        InjuredLeg.left => 'اليسرى',
        InjuredLeg.right => 'اليمنى',
        InjuredLeg.none => 'غير محددة',
      };

  static InjuredLeg fromCode(String? c) => switch (c) {
        'L' => InjuredLeg.left,
        'R' => InjuredLeg.right,
        _ => InjuredLeg.none,
      };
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
    this.surgeryDate,
    this.notes = '',
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String username;
  final String therapistId;
  final String therapistName;

  /// Rehab settings
  final InjuredLeg injuredLeg;

  /// Target % of body weight on the injured leg (20–50).
  final int targetPct;

  /// Allowed ± around the target (5 or 10).
  final int tolerancePct;

  /// Personal / clinical info
  final int? age;
  final String? phone;
  final DateTime? surgeryDate;
  final String notes;

  /// false = archived (hidden from the main list, can't be deleted).
  final bool active;

  final DateTime? createdAt;
  final DateTime? updatedAt;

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
    return Patient(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      username: (d['username'] as String?) ?? '',
      therapistId: (d['therapistId'] as String?) ?? '',
      therapistName: (d['therapistName'] as String?) ?? '',
      injuredLeg: InjuredLegX.fromCode(d['injuredLeg'] as String?),
      targetPct: (d['targetPct'] as num?)?.toInt() ?? 50,
      tolerancePct: (d['tolerancePct'] as num?)?.toInt() ?? 5,
      age: (d['age'] as num?)?.toInt(),
      phone: d['phone'] as String?,
      surgeryDate: ts(d['surgeryDate']),
      notes: (d['notes'] as String?) ?? '',
      active: (d['active'] as bool?) ?? true,
      createdAt: ts(d['createdAt']),
      updatedAt: ts(d['updatedAt']),
    );
  }

  /// Fields the therapist edits. (id, username, therapist and timestamps are handled separately.)
  Map<String, dynamic> editableFields() => {
        'name': name,
        'injuredLeg': injuredLeg.code,
        'targetPct': injuredLeg == InjuredLeg.none ? 50 : targetPct,
        'tolerancePct': tolerancePct,
        'age': age,
        'phone': phone,
        'surgeryDate': surgeryDate == null ? null : Timestamp.fromDate(surgeryDate!),
        'notes': notes,
        'active': active,
      };

  Patient copyWith({
    String? name,
    InjuredLeg? injuredLeg,
    int? targetPct,
    int? tolerancePct,
    int? age,
    String? phone,
    DateTime? surgeryDate,
    String? notes,
    bool? active,
    bool clearAge = false,
    bool clearPhone = false,
    bool clearSurgeryDate = false,
  }) =>
      Patient(
        id: id,
        name: name ?? this.name,
        username: username,
        therapistId: therapistId,
        therapistName: therapistName,
        injuredLeg: injuredLeg ?? this.injuredLeg,
        targetPct: targetPct ?? this.targetPct,
        tolerancePct: tolerancePct ?? this.tolerancePct,
        age: clearAge ? null : (age ?? this.age),
        phone: clearPhone ? null : (phone ?? this.phone),
        surgeryDate: clearSurgeryDate ? null : (surgeryDate ?? this.surgeryDate),
        notes: notes ?? this.notes,
        active: active ?? this.active,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}
