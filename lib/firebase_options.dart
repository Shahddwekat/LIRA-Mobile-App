// PLACEHOLDER — this file is replaced when you run:
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure
//
// flutterfire writes the real keys of YOUR Firebase project here.
// Until then the app builds, but stops at start-up with the message below.

import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'Firebase is not configured yet. Run "flutterfire configure" in the project folder.',
      );
}
