import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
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
    final s = S.of(context);
    final async = ref.watch(patientProvider(patientId));
    final menu = AccountMenu(
      onChangePassword: () => showChangePasswordDialog(context),
      onSignOut: () => ref.read(authRepositoryProvider).signOut(),
    );

    return Scaffold(
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => CenterMessage(icon: Icons.error_outline, text: s.error(e), action: menu),
          data: (p) {
            if (p == null) {
              return CenterMessage(icon: Icons.person_off_outlined, text: s.profileMissing, action: menu);
            }
            if (!p.active) {
              return CenterMessage(icon: Icons.pause_circle_outline, text: s.profilePaused(p.therapistName), action: menu);
            }
            return _PatientBody(p: p, menu: menu);
          },
        ),
      ),
    );
  }
}

class _PatientBody extends ConsumerWidget {
  const _PatientBody({required this.p, required this.menu});

  final Patient p;
  final Widget menu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final weeks = p.weeksSinceSurgery;
    final firstName = p.name.split(' ').first;
    final sessionCount = ref.watch(patientSessionsProvider(p.id)).valueOrNull?.length ?? 0;

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      // ---- greeting ----
      Row(children: [
        NameAvatar(p.name, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.hello(firstName),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
            if (weeks != null) Text(s.weekN(weeks), style: const TextStyle(color: LiraColors.muted)),
          ]),
        ),
        menu,
      ]),
      const SizedBox(height: 18),

      // ---- target ----
      HeroCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(s.yourTarget,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            InjuredLegChip(p.injuredLeg, onDark: true),
          ]),
          const SizedBox(height: 18),
          TargetSplitBar(targetLeftPct: p.targetLeftPct, tolerancePct: p.tolerancePct, onDark: true),
          const SizedBox(height: 14),
          Text(
            p.injuredLeg == InjuredLeg.none ? s.evenTarget : s.targetSentence(p.targetPct, p.injuredLeg),
            style: const TextStyle(color: Colors.white, height: 1.5),
          ),
          if (p.therapistName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(s.setBy(p.therapistName), style: TextStyle(color: Colors.white.withAlpha(170), fontSize: 12)),
          ],
        ]),
      ),
      const SizedBox(height: 12),

      // ---- quick stats ----
      Row(children: [
        Expanded(
          child: StatTile(
            icon: Icons.event_available_outlined,
            value: weeks?.toString() ?? '—',
            label: s.weeksLabel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(icon: Icons.fitness_center_rounded, value: '$sessionCount', label: s.sessionsLabel),
        ),
      ]),
      const SizedBox(height: 16),

      // ---- start ----
      FilledButton.icon(
        // Temporary: opens the existing debug session screen until the real session screen is built.
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DebugSessionScreen())),
        icon: const Icon(Icons.play_arrow_rounded, size: 28),
        label: Text(s.startSession),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
      ),
      const SizedBox(height: 16),

      SectionCard(title: s.mySessions, icon: Icons.timeline, child: SessionsList(patientId: p.id)),
    ]);
  }
}
