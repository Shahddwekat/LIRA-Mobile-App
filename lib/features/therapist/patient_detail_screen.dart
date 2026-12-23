import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../data/models/patient.dart';
import '../common/ui.dart';
import '../patient/sessions_list.dart';
import 'patient_form_screen.dart';

/// Therapist view of one patient: info, rehab plan, notes, sessions.
class PatientDetailScreen extends ConsumerWidget {
  const PatientDetailScreen({super.key, required this.patientId});

  final String patientId;

  Future<void> _toggleArchive(BuildContext context, WidgetRef ref, Patient p) async {
    final archive = p.active;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(archive ? 'أرشفة المريض؟' : 'إرجاع المريض؟'),
        content: Text(archive
            ? 'رح يختفي ${p.name} من القائمة الرئيسية، وبتضل كل بياناته محفوظة. بتقدر ترجعه بأي وقت.'
            : 'رح يرجع ${p.name} لقائمة المرضى النشطين.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(archive ? 'أرشفة' : 'إرجاع')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(patientRepositoryProvider).setActive(p.id, !archive);
      if (context.mounted) showSnack(context, archive ? 'تمت الأرشفة' : 'تم إرجاع المريض');
    } catch (e) {
      if (context.mounted) showSnack(context, 'تعذّر الحفظ: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(patientProvider(patientId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: CenterMessage(icon: Icons.error_outline, text: '$e')),
      data: (p) {
        if (p == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const CenterMessage(icon: Icons.person_off_outlined, text: 'المريض غير موجود'),
          );
        }
        final weeks = p.weeksSinceSurgery;
        return Scaffold(
          appBar: AppBar(
            title: Text(p.name),
            actions: [
              IconButton(
                tooltip: 'تعديل',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PatientFormScreen(existing: p)),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'archive') _toggleArchive(context, ref, p);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'archive', child: Text(p.active ? 'أرشفة المريض' : 'إرجاع من الأرشيف')),
                ],
              ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (!p.active)
              Card(
                color: Colors.grey.shade200,
                child: const ListTile(leading: Icon(Icons.archive_outlined), title: Text('هذا المريض مؤرشف')),
              ),
            SectionCard(
              title: 'خطة التأهيل',
              trailing: InjuredLegChip(p.injuredLeg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TargetSplitBar(targetLeftPct: p.targetLeftPct, tolerancePct: p.tolerancePct),
                const SizedBox(height: 12),
                InfoRow('الهدف على الرجل المصابة',
                    p.injuredLeg == InjuredLeg.none ? '50 / 50' : '${p.targetPct}%'),
                InfoRow('تاريخ العملية', formatDate(p.surgeryDate)),
                if (weeks != null) InfoRow('منذ العملية', '$weeks أسبوع'),
              ]),
            ),
            SectionCard(
              title: 'البيانات الشخصية',
              child: Column(children: [
                InfoRow('اسم المستخدم', p.username),
                InfoRow('العمر', p.age?.toString() ?? '—'),
                InfoRow('الهاتف', (p.phone ?? '').isEmpty ? '—' : p.phone!),
                InfoRow('تاريخ الإضافة', formatDate(p.createdAt)),
                InfoRow('آخر تعديل', formatDate(p.updatedAt)),
              ]),
            ),
            SectionCard(
              title: 'ملاحظات المعالج',
              child: Text(p.notes.isEmpty ? 'لا توجد ملاحظات' : p.notes),
            ),
            SectionCard(title: 'الجلسات', child: SessionsList(patientId: p.id)),
          ]),
        );
      },
    );
  }
}
