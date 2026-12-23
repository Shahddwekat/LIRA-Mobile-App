import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../common/ui.dart';
import 'therapist_signup_screen.dart';

enum _LoginAs { patient, therapist }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _password = TextEditingController();
  _LoginAs _as = _LoginAs.patient;
  bool _busy = false;
  bool _hide = true;

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final s = S.of(context);
    setState(() => _busy = true);
    final auth = ref.read(authRepositoryProvider);
    try {
      if (_as == _LoginAs.therapist) {
        await auth.signInTherapist(email: _id.text, password: _password.text);
      } else {
        await auth.signInPatient(username: _id.text, password: _password.text);
      }
      // AuthGate switches the screen by itself when the login succeeds.
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final s = S.of(context);
    if (_as == _LoginAs.patient) {
      showSnack(context, s.askTherapistForPassword);
      return;
    }
    if (_id.text.trim().isEmpty) {
      showSnack(context, s.typeEmailFirst);
      return;
    }
    try {
      await ref.read(authRepositoryProvider).sendTherapistPasswordReset(_id.text);
      if (mounted) showSnack(context, s.resetSent);
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final isTherapist = _as == _LoginAs.therapist;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // ---- brand block ----
                HeroCard(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Align(alignment: AlignmentDirectional.centerEnd, child: LanguageButton(onDark: true)),
                    const SizedBox(height: 8),
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: LiraColors.peach, borderRadius: BorderRadius.circular(20)),
                      child: const Icon(Icons.accessibility_new_rounded, size: 36, color: LiraColors.onPeach),
                    ),
                    const SizedBox(height: 16),
                    const Text('LIRA',
                        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 4, color: Colors.white)),
                    Text(s.appTagline, style: TextStyle(color: Colors.white.withAlpha(200))),
                  ]),
                ),
                const SizedBox(height: 24),

                Text(s.welcomeBack,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
                const SizedBox(height: 4),
                Text(s.loginHint, style: const TextStyle(color: LiraColors.muted)),
                const SizedBox(height: 18),

                // ---- patient / therapist switch ----
                _RoleSwitch(
                  value: _as,
                  onChanged: (v) => setState(() {
                    _as = v;
                    _id.clear();
                  }),
                ),
                const SizedBox(height: 16),

                Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextFormField(
                      controller: _id,
                      keyboardType: isTherapist ? TextInputType.emailAddress : TextInputType.text,
                      textDirection: TextDirection.ltr,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: isTherapist ? s.email : s.username,
                        helperText: isTherapist ? null : s.usernameFromTherapist,
                        prefixIcon: Icon(isTherapist ? Icons.email_outlined : Icons.badge_outlined),
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty ? s.requiredField : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: _hide,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: s.password,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                      validator: (v) => (v ?? '').isEmpty ? s.requiredField : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ]),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(onPressed: _busy ? null : _forgot, child: Text(s.forgotPassword)),
                ),
                const SizedBox(height: 4),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                        )
                      : Text(s.signIn),
                ),
                const SizedBox(height: 16),
                if (isTherapist)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => const TherapistSignupScreen())),
                    child: Text(s.newTherapist),
                  )
                else
                  Text(s.noAccountPatient, textAlign: TextAlign.center, style: const TextStyle(color: LiraColors.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two big pills: Patient | Therapist.
class _RoleSwitch extends StatelessWidget {
  const _RoleSwitch({required this.value, required this.onChanged});

  final _LoginAs value;
  final ValueChanged<_LoginAs> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget pill(_LoginAs v, IconData icon, String label) {
      final on = v == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: on ? LiraColors.green : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 20, color: on ? Colors.white : LiraColors.muted),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : LiraColors.muted)),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        pill(_LoginAs.patient, Icons.person_outline, s.patient),
        pill(_LoginAs.therapist, Icons.medical_services_outlined, s.therapist),
      ]),
    );
  }
}
