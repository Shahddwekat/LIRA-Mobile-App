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

/// Add a patient in short steps (or edit one with the same steps, minus the login step).
///   1. Who is the patient   2. Injury & surgery   3. Platform target   4. Login (new only)
class PatientWizardScreen extends ConsumerStatefulWidget {
  const PatientWizardScreen({super.key, this.existing});

  /// null = new patient.
  final Patient? existing;

  @override
  ConsumerState<PatientWizardScreen> createState() => _PatientWizardScreenState();
}

class _PatientWizardScreenState extends ConsumerState<PatientWizardScreen> {
  final _forms = List.generate(4, (_) => GlobalKey<FormState>());
  int _step = 0;
  bool _busy = false;

  // step 1
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _phone;
  // step 2
  InjuredLeg? _leg;
  DateTime? _injuryDate;
  String? _cause;
  DateTime? _surgeryDate;
  String? _graft;
  late Set<String> _assoc;
  late final TextEditingController _notes;
  // step 3
  late int _target;
  late int _tol;
  // step 4
  final _username = TextEditingController();
  late final TextEditingController _password;

  bool get _isNew => widget.existing == null;
  int get _total => _isNew ? 4 : 3;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _age = TextEditingController(text: p?.age?.toString() ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');
    _leg = p?.injuredLeg;
    _injuryDate = p?.injuryDate;
    _cause = p?.injuryCause;
    _surgeryDate = p?.surgeryDate;
    _graft = p?.graftType;
    _assoc = {...?p?.associatedInjuries};
    _notes = TextEditingController(text: p?.notes ?? '');
    _target = p?.targetPct ?? 40;
    _tol = p?.tolerancePct ?? 5;
    _password = TextEditingController(text: _generatePassword());
  }

  @override
  void dispose() {
    for (final c in [_name, _age, _phone, _notes, _username, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _generatePassword() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Patient _buildPatient() {
    final b = widget.existing;
    final phone = _phone.text.trim();
    return Patient(
      id: b?.id ?? '',
      name: _name.text.trim(),
      username: b?.username ?? '',
      therapistId: b?.therapistId ?? '',
      therapistName: b?.therapistName ?? '',
      injuredLeg: _leg ?? InjuredLeg.none,
      targetPct: _target,
      tolerancePct: _tol,
      age: int.tryParse(_age.text.trim()),
      phone: phone.isEmpty ? null : phone,
      injuryDate: _injuryDate,
      injuryCause: _cause,
      surgeryDate: _surgeryDate,
      graftType: _graft,
      associatedInjuries: _assoc.toList(),
      notes: _notes.text.trim(),
      active: b?.active ?? true,
    );
  }

  // ------------------------------------------------------------ navigation

  void _next() {
    final s = S.of(context);
    if (!(_forms[_step].currentState?.validate() ?? true)) return;
    if (_step == 1 && _leg == null) {
      showSnack(context, s.pickInjuredLeg, error: true);
      return;
    }
    if (_step < _total - 1) {
      setState(() => _step++);
    } else {
      _save();
    }
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _save() async {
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

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final titles = [s.stepPersonal, s.stepInjury, s.stepTarget, s.stepLogin];
    final last = _step == _total - 1;

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? s.newPatient : s.editPatient)),
      body: Column(children: [
        // ---- step header ----
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (var i = 0; i < _total; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= _step ? LiraColors.green : LiraColors.sageLight,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (i < _total - 1) const SizedBox(width: 6),
              ],
            ]),
            const SizedBox(height: 14),
            Text(s.stepOf(_step + 1, _total), style: const TextStyle(color: LiraColors.muted, fontSize: 13)),
            Text(titles[_step],
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
          ]),
        ),

        // ---- step content ----
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: switch (_step) {
                  0 => _stepPersonal(s),
                  1 => _stepInjury(s),
                  2 => _stepTarget(s),
                  _ => _stepLogin(s),
                },
              ),
            ),
          ),
        ),

        // ---- buttons ----
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              if (_step > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _back,
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: Text(s.back),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _busy ? null : _next,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                        )
                      : Text(!last ? s.next : (_isNew ? s.createPatient : s.saveChanges)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  // ---- step 1: who ----
  Widget _stepPersonal(S s) => Form(
        key: _forms[0],
        child: SectionCard(
          child: Column(children: [
            TextFormField(
              controller: _name,
              autofocus: _isNew,
              decoration: InputDecoration(labelText: s.fullNameRequired, prefixIcon: const Icon(Icons.person_outline)),
              validator: (v) => (v ?? '').trim().length < 2 ? s.typePatientName : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _age,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: '${s.age} (${s.optional})',
                prefixIcon: const Icon(Icons.cake_outlined),
              ),
              validator: (v) {
                if ((v ?? '').isEmpty) return null;
                final n = int.tryParse(v!);
                return n == null || n < 5 || n > 110 ? s.invalidAge : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: '${s.phone} (${s.optional})',
                prefixIcon: const Icon(Icons.phone_outlined),
              ),
            ),
          ]),
        ),
      );

  // ---- step 2: injury & surgery ----
  Widget _stepInjury(S s) => Form(
        key: _forms[1],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionCard(
            title: s.injuredLeg,
            icon: Icons.accessibility_new_rounded,
            child: SegmentedButton<InjuredLeg>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: [
                ButtonSegment(value: InjuredLeg.left, label: Text(s.leg(InjuredLeg.left))),
                ButtonSegment(value: InjuredLeg.right, label: Text(s.leg(InjuredLeg.right))),
              ],
              selected: {if (_leg != null && _leg != InjuredLeg.none) _leg!},
              onSelectionChanged: (v) => setState(() => _leg = v.isEmpty ? null : v.first),
            ),
          ),
          SectionCard(
            title: s.injuryDate,
            icon: Icons.flash_on_rounded,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _DateField(
                value: _injuryDate,
                hint: '${s.pickDate} (${s.optional})',
                onChanged: (d) => setState(() => _injuryDate = d),
              ),
              const SizedBox(height: 14),
              Text(s.howInjured, style: const TextStyle(color: LiraColors.muted)),
              const SizedBox(height: 8),
              _ChoiceRow(
                options: InjuryCodes.causes,
                selected: _cause,
                label: s.cause,
                onChanged: (v) => setState(() => _cause = v),
              ),
            ]),
          ),
          SectionCard(
            title: s.surgeryDate,
            icon: Icons.medical_services_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _DateField(
                value: _surgeryDate,
                hint: s.noSurgeryYet,
                allowFuture: true,
                onChanged: (d) => setState(() => _surgeryDate = d),
              ),
              const SizedBox(height: 14),
              Text(s.surgeryType, style: const TextStyle(color: LiraColors.muted)),
              const SizedBox(height: 8),
              _ChoiceRow(
                options: InjuryCodes.grafts,
                selected: _graft,
                label: s.graft,
                onChanged: (v) => setState(() => _graft = v),
              ),
            ]),
          ),
          SectionCard(
            title: s.associatedInjuries,
            icon: Icons.add_circle_outline,
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in InjuryCodes.associated)
                FilterChip(
                  label: Text(s.assoc(a)),
                  selected: _assoc.contains(a),
                  onSelected: (on) => setState(() => on ? _assoc.add(a) : _assoc.remove(a)),
                ),
            ]),
          ),
          SectionCard(
            title: s.restrictions,
            icon: Icons.sticky_note_2_outlined,
            child: TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(hintText: s.restrictionsHint, fillColor: LiraColors.mint),
            ),
          ),
        ]),
      );

  // ---- step 3: platform target ----
  Widget _stepTarget(S s) {
    final leg = _leg ?? InjuredLeg.none;
    final targetLeft = switch (leg) {
      InjuredLeg.left => _target,
      InjuredLeg.right => 100 - _target,
      InjuredLeg.none => 50,
    };
    return Form(
      key: _forms[2],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.stepTargetHint, style: const TextStyle(color: LiraColors.muted, height: 1.5)),
        const SizedBox(height: 14),
        HeroCard(child: TargetSplitBar(targetLeftPct: targetLeft, tolerancePct: _tol, onDark: true)),
        const SizedBox(height: 14),
        SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(leg == InjuredLeg.none ? s.targetNoneHint : s.targetHint(_target),
                style: const TextStyle(color: LiraColors.greenDark, fontWeight: FontWeight.w600)),
            Slider(
              value: _target.toDouble(),
              min: 20,
              max: 50,
              divisions: 6,
              label: '$_target%',
              onChanged: leg == InjuredLeg.none ? null : (v) => setState(() => _target = v.round()),
            ),
            const SizedBox(height: 4),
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
          ]),
        ),
      ]),
    );
  }

  // ---- step 4: login ----
  Widget _stepLogin(S s) => Form(
        key: _forms[3],
        child: SectionCard(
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
            const SizedBox(height: 12),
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
      );
}

/// Tappable date box with a clear button.
class _DateField extends StatelessWidget {
  const _DateField({required this.value, required this.hint, required this.onChanged, this.allowFuture = false});

  final DateTime? value;
  final String hint;
  final ValueChanged<DateTime?> onChanged;
  final bool allowFuture;

  @override
  Widget build(BuildContext context) {
    Future<void> pick() async {
      final now = DateTime.now();
      final d = await showDatePicker(
        context: context,
        initialDate: value ?? now,
        firstDate: DateTime(now.year - 10),
        lastDate: allowFuture ? now.add(const Duration(days: 365)) : now,
      );
      if (d != null) onChanged(d);
    }

    return Material(
      color: LiraColors.mint,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: pick,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(children: [
            const Icon(Icons.event_outlined, color: LiraColors.green),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value == null ? hint : formatDate(value),
                style: TextStyle(
                  color: value == null ? LiraColors.muted : LiraColors.greenDark,
                  fontWeight: value == null ? FontWeight.w400 : FontWeight.w700,
                ),
              ),
            ),
            if (value != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => onChanged(null),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Single-choice chips; tapping the selected one again clears it.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.options, required this.selected, required this.label, required this.onChanged});

  final List<String> options;
  final String? selected;
  final String Function(String) label;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          ChoiceChip(
            label: Text(label(o)),
            selected: selected == o,
            onSelected: (on) => onChanged(on ? o : null),
          ),
      ]);
}
