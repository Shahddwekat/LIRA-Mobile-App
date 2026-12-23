import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/firebase_providers.dart';
import 'features/auth/login_screen.dart';
import 'features/common/ui.dart';
import 'features/patient/patient_home_screen.dart';
import 'features/therapist/patients_list_screen.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? firebaseError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    firebaseError = e;
  }
  runApp(ProviderScope(child: LiraApp(firebaseError: firebaseError)));
}

class LiraApp extends StatelessWidget {
  const LiraApp({super.key, this.firebaseError});

  final Object? firebaseError;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'LIRA',
        debugShowCheckedModeBanner: false,
        // Arabic, right-to-left everywhere.
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.teal,
          scaffoldBackgroundColor: const Color(0xFFF6F5F1),
        ),
        home: firebaseError != null
            ? Scaffold(
                body: CenterMessage(
                  icon: Icons.cloud_off,
                  text: 'Firebase غير مُعدّ بعد.\n$firebaseError',
                ),
              )
            : const AuthGate(),
      );
}

/// Decides which home to show: login, therapist, or patient.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    if (auth.isLoading) return const _Loading();
    if (auth.valueOrNull == null) return const LoginScreen();

    final profile = ref.watch(currentUserProvider);
    return profile.when(
      loading: () => const _Loading(),
      error: (e, _) => _ProfileProblem(text: 'تعذّر تحميل الحساب\n$e'),
      data: (user) {
        // Right after a therapist signs up, the profile takes a moment to appear.
        if (user == null) return const _ProfileProblem(text: 'جاري تجهيز الحساب...', waiting: true);
        return user.isTherapist
            ? const PatientsListScreen()
            : PatientHomeScreen(patientId: user.uid);
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _ProfileProblem extends ConsumerWidget {
  const _ProfileProblem({required this.text, this.waiting = false});

  final String text;
  final bool waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: CenterMessage(
          icon: waiting ? Icons.hourglass_top : Icons.error_outline,
          text: text,
          action: TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: const Text('تسجيل الخروج'),
          ),
        ),
      );
}
