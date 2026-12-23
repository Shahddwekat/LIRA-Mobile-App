import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../common/ui.dart';

class TherapistSignupScreen extends ConsumerStatefulWidget {
  const TherapistSignupScreen({super.key});

  @override
  ConsumerState<TherapistSignupScreen> createState() => _TherapistSignupScreenState();
}

class _TherapistSignupScreenState extends ConsumerState<TherapistSignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final s = S.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signUpTherapist(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          );
      // Signed in now; close this screen so AuthGate shows the therapist home.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(actions: const [LanguageButton(), SizedBox(width: 12)]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.createTherapistAccount,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
                  const SizedBox(height: 4),
                  Text(s.signupHint, style: const TextStyle(color: LiraColors.muted)),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _name,
                    decoration: InputDecoration(labelText: s.fullName, prefixIcon: const Icon(Icons.person_outline)),
                    validator: (v) => (v ?? '').trim().length < 2 ? s.typeYourName : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: s.email, prefixIcon: const Icon(Icons.email_outlined)),
                    validator: (v) => (v ?? '').contains('@') ? null : s.invalidEmail,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: s.password, prefixIcon: const Icon(Icons.lock_outline)),
                    validator: (v) => (v ?? '').length < 6 ? s.min6 : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: s.confirmPassword, prefixIcon: const Icon(Icons.lock_reset)),
                    validator: (v) => v != _password.text ? s.passwordsDontMatch : null,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                          )
                        : Text(s.createAccount),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
