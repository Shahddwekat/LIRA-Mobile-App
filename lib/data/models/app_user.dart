import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { therapist, patient }

/// Stored in users/{uid}. Holds who the person is and their role.
class AppUser {
  const AppUser({
    required this.uid,
    required this.role,
    required this.name,
    this.email,
    this.username,
    this.therapistId,
  });

  final String uid;
  final UserRole role;
  final String name;

  /// Therapists sign in with an email.
  final String? email;

  /// Patients sign in with a username the therapist gave them.
  final String? username;

  /// For patients: the therapist who owns this patient.
  final String? therapistId;

  bool get isTherapist => role == UserRole.therapist;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppUser(
      uid: doc.id,
      role: d['role'] == 'therapist' ? UserRole.therapist : UserRole.patient,
      name: (d['name'] as String?) ?? '',
      email: d['email'] as String?,
      username: d['username'] as String?,
      therapistId: d['therapistId'] as String?,
    );
  }
}
