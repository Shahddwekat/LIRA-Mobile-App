import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/patient.dart';
import '../models/progress_entry.dart';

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

  Future<void> saveMotorPlan(String id, MotorPlan plan) => _patients.doc(id).update({
        'motor': plan.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---- live session: patients/{id}/live/current ----
  // The therapist's app writes the motor status here about once a second while a
  // session runs; the patient's app shows it and can ask to stop.
  DocumentReference<Map<String, dynamic>> _live(String id) =>
      _patients.doc(id).collection('live').doc('current');

  Future<void> setLive(String patientId, Map<String, dynamic> data) =>
      _live(patientId).set({...data, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  Future<void> startLive(String patientId, Map<String, dynamic> data) => _live(patientId).set({
        ...data,
        'stopRequested': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> endLive(String patientId) =>
      _live(patientId).set({'running': false, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  /// Patient side: ask the therapist's app to stop the motor.
  Future<void> requestStop(String patientId) => _live(patientId).update({
        'stopRequested': true,
        'stopRequestedAt': FieldValue.serverTimestamp(),
      });

  Stream<Map<String, dynamic>?> watchLive(String patientId) =>
      _live(patientId).snapshots().map((d) => d.data());

  Future<void> setActive(String id, bool active) => _patients.doc(id).update({
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Saves a finished session's summary under patients/{id}/sessions.
  /// Saves a session. Works offline too: the write is kept on this device and
  /// uploaded by Firebase when there is internet again.
  /// Returns true if Firebase confirmed it within a few seconds, false if it is
  /// waiting to upload.
  Future<bool> addSession(String patientId, Map<String, dynamic> summary) async {
    final write = _patients.doc(patientId).collection('sessions').doc().set({
      ...summary,
      'createdAt': FieldValue.serverTimestamp(),
    });
    try {
      await write.timeout(const Duration(seconds: 4));
      return true;
    } on TimeoutException {
      write.ignore(); // still pending: it uploads by itself later
      return false;
    }
  }

  /// Session summaries of a patient, newest first.
  Stream<List<Map<String, dynamic>>> watchSessions(String patientId) => _patients
      .doc(patientId)
      .collection('sessions')
      .orderBy('startedAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  // ---------------------------------------------------------------- progress

  CollectionReference<Map<String, dynamic>> _progress(String patientId) =>
      _patients.doc(patientId).collection('progress');

  /// Progress checks of a patient, oldest first (for charts and timeline).
  Stream<List<ProgressEntry>> watchProgress(String patientId) => _progress(patientId)
      .orderBy('date')
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(ProgressEntry.fromDoc).toList());

  /// Adds (or, with an id, replaces) a progress check, then refreshes the copy of
  /// the latest values kept on the patient (phase, flexion, pain) for the list.
  Future<void> saveProgress(String patientId, ProgressEntry e) async {
    final data = {...e.toMap(), 'updatedAt': FieldValue.serverTimestamp()};
    if (e.id.isEmpty) {
      await _progress(patientId).add({...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await _progress(patientId).doc(e.id).set(data, SetOptions(merge: true));
    }
    await _refreshLatest(patientId);
  }

  Future<void> deleteProgress(String patientId, String entryId) async {
    await _progress(patientId).doc(entryId).delete();
    await _refreshLatest(patientId);
  }

  Future<void> _refreshLatest(String patientId) async {
    final q = await _progress(patientId).orderBy('date', descending: true).limit(1).get();
    final latest = q.docs.isEmpty ? null : ProgressEntry.fromDoc(q.docs.first);
    await _patients.doc(patientId).update({
      'phase': latest?.phase,
      'lastFlexion': latest?.flexion,
      'lastPain': latest?.pain,
      'lastProgressAt': latest == null ? null : Timestamp.fromDate(latest.date),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
