import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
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
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _surgery ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now.add(const Duration(days: 180)),
      helpText: 'تاريخ العملية',
    );
    if (d != null) setState(() => _surgery = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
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
        showSnack(context, 'تم الحفظ');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showSnack(context, '${AuthFailure.from(e)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// After creating the account, show what to give the patient.
  Future<void> _showCredentials() {
    final uname = AuthRepository.normalizeUsername(_username.text);
    final text = 'حسابك على تطبيق LIRA\nاسم المستخدم: $uname\nكلمة السر: ${_password.text}';
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
        title: const Text('تم إنشاء حساب المريض'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('أعطِ المريض بيانات الدخول هاي. ما رح تقدر تشوف كلمة السر مرة ثانية.'),
          const SizedBox(height: 16),
          InfoRow('اسم المستخدم', uname),
          InfoRow('كلمة السر', _password.text),
        ]),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              showSnack(ctx, 'تم النسخ');
            },
            icon: const Icon(Icons.copy),
            label: const Text('نسخ'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('تم')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    const gap = SizedBox(height: 12);
    final targetLeft = switch (_leg) {
      InjuredLeg.left => _target,
      InjuredLeg.right => 100 - _target,
      InjuredLeg.none => 50,
    };

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'مريض جديد' : 'تعديل بيانات المريض')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            title: 'البيانات الشخصية',
            child: Column(children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'الاسم الكامل *', border: OutlineInputBorder()),
                validator: (v) => (v ?? '').trim().length < 2 ? 'اكتب اسم المريض' : null,
              ),
              gap,
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _age,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'العمر', border: OutlineInputBorder()),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return null;
                      final n = int.tryParse(v!);
                      return n == null || n < 5 || n > 110 ? 'عمر غير صحيح' : null;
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
                    decoration: const InputDecoration(labelText: 'رقم الهاتف', border: OutlineInputBorder()),
                  ),
                ),
              ]),
            ]),
          ),
          if (_isNew)
            SectionCard(
              title: 'بيانات الدخول للمريض',
              child: Column(children: [
                TextFormField(
                  controller: _username,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'اسم المستخدم *',
                    helperText: 'أحرف إنجليزية صغيرة وأرقام، مثلاً ahmad.k',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => AuthRepository.isValidUsername(v ?? '')
                      ? null
                      : '3–30 حرف: a-z أو 0-9 أو . _ -',
                ),
                gap,
                TextFormField(
                  controller: _password,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'كلمة سر مؤقتة *',
                    helperText: 'المريض بيقدر يغيّرها من التطبيق',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: 'توليد كلمة سر',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => setState(() => _password.text = _generatePassword()),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 6 ? '6 أحرف على الأقل' : null,
                ),
              ]),
            ),
          SectionCard(
            title: 'الإصابة وخطة التأهيل',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('الرجل المصابة', style: TextStyle(color: muted)),
              const SizedBox(height: 6),
              SegmentedButton<InjuredLeg>(
                segments: const [
                  ButtonSegment(value: InjuredLeg.left, label: Text('اليسرى')),
                  ButtonSegment(value: InjuredLeg.right, label: Text('اليمنى')),
                  ButtonSegment(value: InjuredLeg.none, label: Text('غير محددة')),
                ],
                selected: {_leg},
                onSelectionChanged: (s) => setState(() => _leg = s.first),
              ),
              gap,
              OutlinedButton.icon(
                onPressed: _pickSurgeryDate,
                icon: const Icon(Icons.event),
                label: Text(_surgery == null ? 'تاريخ العملية (اختياري)' : 'تاريخ العملية: ${formatDate(_surgery)}'),
              ),
              if (_surgery != null)
                TextButton(onPressed: () => setState(() => _surgery = null), child: const Text('إزالة التاريخ')),
              gap,
              Text(
                _leg == InjuredLeg.none
                    ? 'الهدف: 50 / 50 (اختر الرجل المصابة لتغييره)'
                    : 'الهدف: $_target% من الوزن على الرجل المصابة',
                style: TextStyle(color: muted),
              ),
              Slider(
                value: _target.toDouble(),
                min: 20,
                max: 50,
                divisions: 6,
                label: '$_target%',
                onChanged: _leg == InjuredLeg.none ? null : (v) => setState(() => _target = v.round()),
              ),
              Text('المسموح حول الهدف', style: TextStyle(color: muted)),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 5, label: Text('±5%')),
                  ButtonSegment(value: 10, label: Text('±10%')),
                ],
                selected: {_tol},
                onSelectionChanged: (s) => setState(() => _tol = s.first),
              ),
              const SizedBox(height: 16),
              TargetSplitBar(targetLeftPct: targetLeft, tolerancePct: _tol),
            ]),
          ),
          SectionCard(
            title: 'ملاحظات المعالج',
            child: TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'نوع العملية، القيود، ملاحظات من الجلسات...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_isNew ? 'إنشاء حساب المريض' : 'حفظ التعديلات'),
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
