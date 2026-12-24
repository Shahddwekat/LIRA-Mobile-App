import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/app_user.dart';
import '../data/models/patient.dart';
import '../data/models/progress_entry.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/patient_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider), ref.watch(firestoreProvider)),
);

final patientRepositoryProvider = Provider<PatientRepository>(
  (ref) => PatientRepository(ref.watch(firestoreProvider)),
);

/// Firebase login state (null = signed out).
final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// The signed-in person's profile from users/{uid} (role, name...).
/// null = signed out, or the profile doesn't exist.
final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromDoc(d) : null);
});

/// Uid of whoever is signed in right now (null = signed out).
/// Every data provider below watches this, so when the account changes
/// (sign out, then sign in as someone else) they all re-read from scratch
/// instead of keeping an old result or an old "permission denied" error.
final _signedInUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).valueOrNull?.uid,
);

/// Therapist: list of their patients.
final myPatientsProvider = StreamProvider.autoDispose<List<Patient>>((ref) {
  final me = ref.watch(currentUserProvider).valueOrNull;
  if (me == null || !me.isTherapist) return Stream.value(const []);
  return ref.watch(patientRepositoryProvider).watchTherapistPatients(me.uid);
});

/// One patient (therapist viewing a patient, or a patient viewing themselves).
final patientProvider = StreamProvider.autoDispose.family<Patient?, String>((ref, id) {
  if (ref.watch(_signedInUidProvider) == null) return Stream.value(null);
  return ref.watch(patientRepositoryProvider).watchPatient(id);
});

final patientSessionsProvider =
    StreamProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, id) {
  if (ref.watch(_signedInUidProvider) == null) return Stream.value(const []);
  return ref.watch(patientRepositoryProvider).watchSessions(id);
});

final patientLiveProvider = StreamProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, id) {
  if (ref.watch(_signedInUidProvider) == null) return Stream.value(null);
  return ref.watch(patientRepositoryProvider).watchLive(id);
});

final patientProgressProvider = StreamProvider.autoDispose.family<List<ProgressEntry>, String>((ref, id) {
  if (ref.watch(_signedInUidProvider) == null) return Stream.value(const []);
  return ref.watch(patientRepositoryProvider).watchProgress(id);
});
