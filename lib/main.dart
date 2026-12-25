import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/firebase_providers.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'features/auth/login_screen.dart';
import 'features/common/lira_logo.dart';
import 'features/common/ui.dart';
import 'features/patient/patient_home_screen.dart';
import 'features/therapist/patients_list_screen.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? firebaseError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    // Keep data on this device, so the app also works on the station's own Wi-Fi
    // (no internet): patients load from the cache and saved sessions upload later.
    try {
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
    } catch (_) {
      // e.g. a second browser tab: the app still works, just without the offline cache
    }
  } catch (e) {
    firebaseError = e;
  }
  runApp(ProviderScope(child: LiraApp(firebaseError: firebaseError)));
}

class LiraApp extends ConsumerWidget {
  const LiraApp({super.key, this.firebaseError});

  final Object? firebaseError;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        title: 'LIRA',
        debugShowCheckedModeBanner: false,
        // Arabic (right-to-left) or English (left-to-right), switchable in the app.
        locale: ref.watch(localeProvider),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildLiraTheme(),
        // On a laptop browser keep the app at a readable width, centred.
        builder: (context, child) => ColoredBox(
          color: LiraColors.mint,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
        home: firebaseError != null ? _FirebaseMissing(error: firebaseError!) : const AuthGate(),
      );
}

class _FirebaseMissing extends StatelessWidget {
  const _FirebaseMissing({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CenterMessage(icon: Icons.cloud_off, text: '${S.of(context).firebaseNotConfigured}\n$error'),
      );
}

/// Decides which home to show: login, therapist, or patient.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final auth = ref.watch(authStateProvider);
    if (auth.isLoading) return const _Loading();
    if (auth.valueOrNull == null) return const LoginScreen();

    final profile = ref.watch(currentUserProvider);
    return profile.when(
      loading: () => const _Loading(),
      error: (e, _) => _ProfileProblem(text: '${s.couldNotLoadAccount}\n${s.error(e)}'),
      data: (user) {
        // Right after a therapist signs up, the profile takes a moment to appear.
        if (user == null) return _ProfileProblem(text: s.preparingAccount, waiting: true);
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
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            LiraLogo(size: 96),
            SizedBox(height: 24),
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: LiraColors.green)),
          ]),
        ),
      );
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
            child: Text(S.of(context).signOut),
          ),
        ),
      );
}
