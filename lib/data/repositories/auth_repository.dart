import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/patient.dart';

/// An error with a short code. The screen turns the code into Arabic or
/// English text (see S.error in core/l10n.dart).
class AuthFailure implements Exception {
  AuthFailure(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null ? code : '$code: $detail';

  factory AuthFailure.from(Object e) {
    if (e is AuthFailure) return e;
    if (e is FirebaseAuthException) {
      return AuthFailure(switch (e.code) {
        'invalid-email' => 'invalid-email',
        'user-disabled' => 'user-disabled',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'wrong-credentials',
        'email-already-in-use' => 'already-exists',
        'weak-password' => 'weak-password',
        'network-request-failed' => 'network',
        'too-many-requests' => 'too-many-requests',
        _ => 'unknown',
      }, e.code);
    }
    if (e is FirebaseException) {
      return AuthFailure(e.code == 'permission-denied' ? 'permission-denied' : 'unknown', e.code);
    }
    return AuthFailure('unknown', '$e');
  }
}

class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Patients don't need a real email. Their username becomes a hidden email
  /// that only Firebase sees, e.g. "ahmad.k" -> "ahmad.k@patients.lira.app".
  static const patientEmailDomain = 'patients.lira.app';

  static String normalizeUsername(String u) => u.trim().toLowerCase();

  static String patientEmail(String username) => '${normalizeUsername(username)}@$patientEmailDomain';

  /// Letters, numbers, dot, dash, underscore. 3–30 characters.
  static bool isValidUsername(String u) => RegExp(r'^[a-z0-9._-]{3,30}$').hasMatch(normalizeUsername(u));

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signInTherapist({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<void> signInPatient({required String username, required String password}) async {
    if (!isValidUsername(username)) throw AuthFailure('invalid-username');
    try {
      await _auth.signInWithEmailAndPassword(email: patientEmail(username), password: password);
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  /// Open sign-up for therapists. Creates the login and users/{uid} with role "therapist".
  Future<void> signUpTherapist({
    required String name,
    required String email,
    required String password,
  }) async {
    if (email.trim().toLowerCase().endsWith('@$patientEmailDomain')) {
      throw AuthFailure('reserved-email');
    }
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await _db.collection('users').doc(cred.user!.uid).set({
        'role': 'therapist',
        'name': name.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  /// The therapist creates a login for a new patient.
  ///
  /// Creating a user with Firebase Auth normally signs the app in as that new
  /// user, which would log the therapist out. To avoid that, the account is
  /// created through a temporary second Firebase app, then the therapist
  /// (still signed in on the main app) writes the patient's documents.
  Future<String> createPatientAccount({
    required String therapistName,
    required String username,
    required String password,
    required Patient data,
  }) async {
    final therapist = _auth.currentUser;
    if (therapist == null) throw AuthFailure('not-signed-in');
    if (!isValidUsername(username)) {
      throw AuthFailure('invalid-username');
    }
    final uname = normalizeUsername(username);

    final tempApp = await Firebase.initializeApp(
      name: 'create-patient-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final tempAuth = FirebaseAuth.instanceFor(app: tempApp);
    try {
      final cred = await _createLogin(tempAuth, uname, password);
      final uid = cred.user!.uid;

      final batch = _db.batch();
      batch.set(_db.collection('users').doc(uid), {
        'role': 'patient',
        'name': data.name.trim(),
        'username': uname,
        'therapistId': therapist.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_db.collection('patients').doc(uid), {
        ...data.editableFields(),
        'username': uname,
        'therapistId': therapist.uid,
        'therapistName': therapistName,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      try {
        await batch.commit();
      } catch (e) {
        // Don't leave a login without a profile behind.
        await cred.user?.delete();
        rethrow;
      }
      return uid;
    } catch (e) {
      throw AuthFailure.from(e);
    } finally {
      await tempAuth.signOut();
      await tempApp.delete();
    }
  }

  Future<UserCredential> _createLogin(FirebaseAuth auth, String uname, String password) async {
    try {
      return await auth.createUserWithEmailAndPassword(email: patientEmail(uname), password: password);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') throw AuthFailure('username-taken', uname);
      rethrow;
    }
  }

  Future<void> sendTherapistPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  /// Any signed-in user can change their own password (needs the current one).
  Future<void> changeMyPassword({required String current, required String next}) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) throw AuthFailure('not-signed-in');
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: current),
      );
      await user.updatePassword(next);
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<void> signOut() => _auth.signOut();
}
