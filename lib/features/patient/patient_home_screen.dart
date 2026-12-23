import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../data/models/patient.dart';
import '../common/change_password_dialog.dart';
import '../common/ui.dart';
import '../session/debug_session_screen.dart';
import 'sessions_list.dart';

/// Patient home: their plan (read-only, set by the therapist), start a session, history.
class PatientHomeScreen extends ConsumerWidget {
  const PatientHomeScreen({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(patientProvider(patientId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('LIRA'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'password') showChangePasswordDialog(context);
              if (v == 'logout') ref.read(authRepositoryProvider).signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'password', child: Text('تغيير كلمة السر')),
              PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
            ],
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => CenterMessage(icon: Icons.error_outline, text: '$e'),
        data: (p) {
          if (p == null) {
            return const CenterMessage(icon: Icons.person_off_outlined, text: 'ما لقينا ملفك. تواصل مع معالجك.');
          }
          if (!p.active) {
            return CenterMessage(
              icon: Icons.archive_outlined,
              text: 'ملفك موقوف حالياً.\nتواصل مع معالجك ${p.therapistName.isEmpty ? '' : '(د. ${p.therapistName})'}',
            );
          }
          return _PatientBody(p);
        },
      ),
    );
  }
}

class _PatientBody extends StatelessWidget {
  const _PatientBody(this.p);

  final Patient p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = p.weeksSinceSurgery;
    final firstName = p.name.split(' ').first;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('أهلاً $firstName 👋', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      if (weeks != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('الأسبوع $weeks بعد العملية', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ),
      const SizedBox(height: 16),
      SectionCard(
        title: 'هدفك على المنصة',
        trailing: InjuredLegChip(p.injuredLeg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TargetSplitBar(targetLeftPct: p.targetLeftPct, tolerancePct: p.tolerancePct),
          const SizedBox(height: 12),
          Text(
            p.injuredLeg == InjuredLeg.none
                ? 'حاول توزّع وزنك بالتساوي على الرجلين.'
                : 'حاول تحط حوالي ${p.targetPct}% من وزنك على الرجل ${p.injuredLeg.labelAr}.',
            style: theme.textTheme.bodyLarge,
          ),
          if (p.therapistName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('حدّد الهدف: د. ${p.therapistName}', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ]),
      ),
      FilledButton.icon(
        // Temporary: opens the existing debug session screen until the real session screen is built.
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DebugSessionScreen())),
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('ابدأ الجلسة'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
      ),
      const SizedBox(height: 16),
      SectionCard(title: 'جلساتي', child: SessionsList(patientId: p.id)),
    ]);
  }
}
