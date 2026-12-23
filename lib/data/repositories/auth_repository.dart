import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/patient.dart';

/// Turns Firebase error codes into Arabic messages the user understands.
class AuthFailure implements Exception {
  AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;

  factory AuthFailure.from(Object e) {
    if (e is AuthFailure) return e;
    if (e is FirebaseAuthException) {
      return AuthFailure(switch (e.code) {
        'invalid-email' => 'صيغة الإيميل غير صحيحة',
        'user-disabled' => 'هذا الحساب موقوف',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'اسم المستخدم أو كلمة السر غير صحيحة',
        'email-already-in-use' => 'هذا الحساب موجود مسبقاً',
        'weak-password' => 'كلمة السر ضعيفة (6 أحرف على الأقل)',
        'network-request-failed' => 'لا يوجد اتصال بالإنترنت',
        'too-many-requests' => 'محاولات كثيرة، جرّب بعد قليل',
        _ => 'حدث خطأ: ${e.code}',
      });
    }
    if (e is FirebaseException && e.code == 'permission-denied') {
      return AuthFailure('ليس لديك صلاحية لهذه العملية');
    }
    return AuthFailure('حدث خطأ غير متوقع: $e');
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
    if (!isValidUsername(username)) throw AuthFailure('اسم المستخدم غير صحيح');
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
      throw AuthFailure('لا يمكن استخدام هذا الإيميل');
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
    if (therapist == null) throw AuthFailure('سجّل الدخول كمعالج أولاً');
    if (!isValidUsername(username)) {
      throw AuthFailure('اسم المستخدم: 3–30 حرف إنجليزي صغير أو أرقام أو . _ -');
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
      if (e.code == 'email-already-in-use') throw AuthFailure('اسم المستخدم "$uname" مستخدم، اختر اسماً آخر');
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
    if (user == null || user.email == null) throw AuthFailure('سجّل الدخول أولاً');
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
