import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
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
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    if (_as == _LoginAs.patient) {
      showSnack(context, 'تواصل مع معالجك ليعطيك كلمة سر جديدة');
      return;
    }
    if (_id.text.trim().isEmpty) {
      showSnack(context, 'اكتب إيميلك أولاً');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).sendTherapistPasswordReset(_id.text);
      if (mounted) showSnack(context, 'أرسلنا رابط تغيير كلمة السر إلى إيميلك');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTherapist = _as == _LoginAs.therapist;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('LIRA',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 4)),
                  const SizedBox(height: 4),
                  Text('محطة التأهيل الذكية',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 32),
                  SegmentedButton<_LoginAs>(
                    segments: const [
                      ButtonSegment(value: _LoginAs.patient, label: Text('مريض'), icon: Icon(Icons.person_outline)),
                      ButtonSegment(value: _LoginAs.therapist, label: Text('معالج'), icon: Icon(Icons.medical_services_outlined)),
                    ],
                    selected: {_as},
                    onSelectionChanged: (s) => setState(() {
                      _as = s.first;
                      _id.clear();
                    }),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _id,
                    keyboardType: isTherapist ? TextInputType.emailAddress : TextInputType.text,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: isTherapist ? 'الإيميل' : 'اسم المستخدم',
                      helperText: isTherapist ? null : 'اسم المستخدم اللي أعطاك ياه المعالج',
                      prefixIcon: Icon(isTherapist ? Icons.email_outlined : Icons.badge_outlined),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: _hide,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'كلمة السر',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                    validator: (v) => (v ?? '').isEmpty ? 'مطلوب' : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(onPressed: _busy ? null : _forgot, child: const Text('نسيت كلمة السر؟')),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('تسجيل الدخول'),
                  ),
                  if (isTherapist) ...[
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.push(
                              context, MaterialPageRoute(builder: (_) => const TherapistSignupScreen())),
                      child: const Text('معالج جديد؟ أنشئ حساباً'),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    Text('ما عندك حساب؟ معالجك هو اللي بيعملك ياه.',
                        textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
