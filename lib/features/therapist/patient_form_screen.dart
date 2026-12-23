import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models/patient.dart';
import '../../data/repositories/auth_repository.dart';
import '../common/ui.dart';

/// Add a new patient (creates their login) or edit an existing one.
class PatientFormScreen extends ConsumerStatefulWidget {
  const PatientFormScreen({super.key, this.existing});

  /// null = new patient.
  final Patient? existing;

  @override
  ConsumerState<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends ConsumerState<PatientFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _age;
  late final TextEditingController _phone;
  late final TextEditingController _notes;
  late InjuredLeg _leg;
  late int _target;
  late int _tol;
  DateTime? _surgery;
  bool _busy = false;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _username = TextEditingController();
    _password = TextEditingController(text: _isNew ? _generatePassword() : '');
    _age = TextEditingController(text: p?.age?.toString() ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');
    _notes = TextEditingController(text: p?.notes ?? '');
    _leg = p?.injuredLeg ?? InjuredLeg.left;
    _target = p?.targetPct ?? 40;
    _tol = p?.tolerancePct ?? 5;
    _surgery = p?.surgeryDate;
  }

  @override
  void dispose() {
    for (final c in [_name, _username, _password, _age, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Easy-to-read temporary password (no 0/O, 1/l confusion).
  static String _generatePassword() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Patient _buildPatient() {
    final base = widget.existing ??
        const Patient(id: '', name: '', username: '', therapistId: '', therapistName: '');
    final age = int.tryParse(_age.text.trim());
    final phone = _phone.text.trim();
    return base.copyWith(
      name: _name.text.trim(),
      injuredLeg: _leg,
      targetPct: _target,
      tolerancePct: _tol,
      age: age,
      clearAge: age == null,
      phone: phone,
      clearPhone: phone.isEmpty,
      surgeryDate: _surgery,
      clearSurgeryDate: _surgery == null,
      notes: _notes.text.trim(),
    );
  }

  Future<void> _pickSurgeryDate() async {
    final s = S.of(context);
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _surgery ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now.add(const Duration(days: 180)),
      helpText: s.surgeryDate,
    );
    if (d != null) setState(() => _surgery = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = S.of(context);
    setState(() => _busy = true);
    try {
      if (_isNew) {
        final me = ref.read(currentUserProvider).valueOrNull;
        await ref.read(authRepositoryProvider).createPatientAccount(
              therapistName: me?.name ?? '',
              username: _username.text,
              password: _password.text,
              data: _buildPatient(),
            );
        if (!mounted) return;
        await _showCredentials();
        if (mounted) Navigator.pop(context);
      } else {
        await ref.read(patientRepositoryProvider).updatePatient(_buildPatient());
        if (!mounted) return;
        showSnack(context, s.saved);
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// After creating the account, show what to give the patient.
  Future<void> _showCredentials() {
    final s = S.of(context);
    final uname = AuthRepository.normalizeUsername(_username.text);
    final text = s.credentialsText(uname, _password.text);
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(color: LiraColors.sageLight, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, color: LiraColors.green, size: 32),
        ),
        title: Text(s.patientCreated),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.giveCredentials, style: const TextStyle(color: LiraColors.muted)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              InfoRow(s.username, uname, ltrValue: true),
              InfoRow(s.password, _password.text, ltrValue: true),
            ]),
          ),
        ]),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              showSnack(ctx, s.copied);
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(s.copy),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            child: Text(s.done),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const gap = SizedBox(height: 12);
    final targetLeft = switch (_leg) {
      InjuredLeg.left => _target,
      InjuredLeg.right => 100 - _target,
      InjuredLeg.none => 50,
    };

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? s.newPatient : s.editPatient)),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          SectionCard(
            title: s.personalInfo,
            icon: Icons.person_outline,
            child: Column(children: [
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: s.fullNameRequired),
                validator: (v) => (v ?? '').trim().length < 2 ? s.typePatientName : null,
              ),
              gap,
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _age,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(labelText: s.age),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return null;
                      final n = int.tryParse(v!);
                      return n == null || n < 5 || n > 110 ? s.invalidAge : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: s.phone),
                  ),
                ),
              ]),
            ]),
          ),
          if (_isNew)
            SectionCard(
              title: s.loginDetails,
              icon: Icons.key_outlined,
              child: Column(children: [
                TextFormField(
                  controller: _username,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: s.usernameRequired,
                    helperText: s.usernameHelp,
                    prefixIcon: const Icon(Icons.alternate_email),
                  ),
                  validator: (v) => AuthRepository.isValidUsername(v ?? '') ? null : s.usernameRule,
                ),
                gap,
                TextFormField(
                  controller: _password,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: s.tempPassword,
                    helperText: s.tempPasswordHelp,
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: s.generatePassword,
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: () => setState(() => _password.text = _generatePassword()),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 6 ? s.min6 : null,
                ),
              ]),
            ),
          SectionCard(
            title: s.rehabPlan,
            icon: Icons.healing_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.injuredLeg, style: const TextStyle(color: LiraColors.muted)),
              const SizedBox(height: 8),
              SegmentedButton<InjuredLeg>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: InjuredLeg.left, label: Text(s.leg(InjuredLeg.left))),
                  ButtonSegment(value: InjuredLeg.right, label: Text(s.leg(InjuredLeg.right))),
                  ButtonSegment(value: InjuredLeg.none, label: Text(s.leg(InjuredLeg.none))),
                ],
                selected: {_leg},
                onSelectionChanged: (v) => setState(() => _leg = v.first),
              ),
              gap,
              OutlinedButton.icon(
                onPressed: _pickSurgeryDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(_surgery == null ? s.surgeryDateOptional : s.surgeryDateValue(formatDate(_surgery))),
              ),
              if (_surgery != null)
                TextButton(onPressed: () => setState(() => _surgery = null), child: Text(s.removeDate)),
              const SizedBox(height: 16),
              Text(
                _leg == InjuredLeg.none ? s.targetNoneHint : s.targetHint(_target),
                style: const TextStyle(color: LiraColors.muted),
              ),
              Slider(
                value: _target.toDouble(),
                min: 20,
                max: 50,
                divisions: 6,
                label: '$_target%',
                onChanged: _leg == InjuredLeg.none ? null : (v) => setState(() => _target = v.round()),
              ),
              Text(s.allowedAround, style: const TextStyle(color: LiraColors.muted)),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 5, label: Text('±5%')),
                  ButtonSegment(value: 10, label: Text('±10%')),
                ],
                selected: {_tol},
                onSelectionChanged: (v) => setState(() => _tol = v.first),
              ),
              const SizedBox(height: 18),
              // Live preview of the plan, same look the patient sees.
              HeroCard(
                padding: const EdgeInsets.all(16),
                child: TargetSplitBar(targetLeftPct: targetLeft, tolerancePct: _tol, onDark: true),
              ),
            ]),
          ),
          SectionCard(
            title: s.therapistNotes,
            icon: Icons.sticky_note_2_outlined,
            child: TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(hintText: s.notesHint, fillColor: LiraColors.mint),
            ),
          ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                  )
                : Text(_isNew ? s.createPatient : s.saveChanges),
          ),
        ]),
      ),
    );
  }
}
