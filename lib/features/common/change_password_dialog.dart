import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import 'ui.dart';

/// Lets the signed-in user (therapist or patient) change their own password.
Future<void> showChangePasswordDialog(BuildContext context) => showDialog(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).changeMyPassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'تم تغيير كلمة السر');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('تغيير كلمة السر'),
        content: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة السر الحالية'),
              validator: (v) => (v ?? '').isEmpty ? 'مطلوب' : null,
            ),
            TextFormField(
              controller: _next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة السر الجديدة'),
              validator: (v) => (v ?? '').length < 6 ? '6 أحرف على الأقل' : null,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ')),
        ],
      );
}
