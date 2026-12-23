import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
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
    final s = S.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).changeMyPassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, s.passwordChanged);
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.changePassword),
      content: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _current,
            obscureText: true,
            decoration: InputDecoration(labelText: s.currentPassword, prefixIcon: const Icon(Icons.lock_outline)),
            validator: (v) => (v ?? '').isEmpty ? s.requiredField : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _next,
            obscureText: true,
            decoration: InputDecoration(labelText: s.newPassword, prefixIcon: const Icon(Icons.lock_reset)),
            validator: (v) => (v ?? '').length < 6 ? s.min6 : null,
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: Text(s.save),
        ),
      ],
    );
  }
}
