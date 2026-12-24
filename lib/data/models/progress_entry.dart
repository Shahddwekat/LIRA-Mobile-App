import 'package:cloud_firestore/cloud_firestore.dart';

/// One progress check by the therapist.
/// Stored in patients/{patientId}/progress/{entryId}.
class ProgressEntry {
  const ProgressEntry({
    this.id = '',
    required this.date,
    this.flexion,
    this.extensionLag,
    this.pain,
    this.swelling,
    this.phase,
  });

  final String id;
  final DateTime date;

  /// Knee bend in degrees (0–150). Higher = better.
  final int? flexion;

  /// Knee straightening in degrees: 0 = fully straight, 5 = 5° short of straight.
  /// Lower = better.
  final int? extensionLag;

  /// 0 (no pain) – 10 (worst).
  final int? pain;

  /// 0 none, 1 mild, 2 moderate, 3 severe.
  final int? swelling;

  /// Rehab phase 1–5.
  final int? phase;

  factory ProgressEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    int? i(Object? v) => (v as num?)?.toInt();
    return ProgressEntry(
      id: doc.id,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      flexion: i(d['flexion']),
      extensionLag: i(d['extensionLag']),
      pain: i(d['pain']),
      swelling: i(d['swelling']),
      phase: i(d['phase']),
    );
  }

  Map<String, dynamic> toMap() => {
        'date': Timestamp.fromDate(date),
        'flexion': flexion,
        'extensionLag': extensionLag,
        'pain': pain,
        'swelling': swelling,
        'phase': phase,
      };
}
