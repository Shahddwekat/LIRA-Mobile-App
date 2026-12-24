import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/patient.dart';

class PatientRepository {
  PatientRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _patients => _db.collection('patients');

  /// All patients of one therapist, newest first.
  /// (Sorted in the app so Firestore doesn't need a composite index.)
  Stream<List<Patient>> watchTherapistPatients(String therapistId) => _patients
      .where('therapistId', isEqualTo: therapistId)
      .snapshots()
      .map((s) => s.docs.map(Patient.fromDoc).toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100))));

  Stream<Patient?> watchPatient(String id) =>
      _patients.doc(id).snapshots().map((d) => d.exists ? Patient.fromDoc(d) : null);

  /// Saves the therapist's edits and keeps users/{id}.name in sync.
  Future<void> updatePatient(Patient p) async {
    final batch = _db.batch();
    batch.update(_patients.doc(p.id), {
      ...p.editableFields(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('users').doc(p.id), {'name': p.name.trim()});
    await batch.commit();
  }

  Future<void> setActive(String id, bool active) => _patients.doc(id).update({
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Saves a finished session's summary under patients/{id}/sessions.
  Future<void> addSession(String patientId, Map<String, dynamic> summary) =>
      _patients.doc(patientId).collection('sessions').add({
        ...summary,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Session summaries of a patient, newest first.
  Stream<List<Map<String, dynamic>>> watchSessions(String patientId) => _patients
      .doc(patientId)
      .collection('sessions')
      .orderBy('startedAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());
}
