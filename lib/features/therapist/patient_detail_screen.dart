import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models/patient.dart';
import '../common/ui.dart';
import '../patient/sessions_list.dart';
import '../session/session_flow_screen.dart';
import 'patient_wizard_screen.dart';
import 'progress_widgets.dart';

/// Therapist view of one patient, in three tabs: Progress · File · Sessions.
class PatientDetailScreen extends ConsumerWidget {
  const PatientDetailScreen({super.key, required this.patientId});

  final String patientId;

  Future<void> _toggleArchive(BuildContext context, WidgetRef ref, Patient p) async {
    final s = S.of(context);
    final archive = p.active;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(archive ? s.archiveQ : s.unarchiveQ),
        content: Text(archive ? s.archiveBody(p.name) : s.unarchiveBody(p.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            child: Text(archive ? s.archive : s.restore),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(patientRepositoryProvider).setActive(p.id, !archive);
      if (context.mounted) showSnack(context, archive ? s.archivedDone : s.restoredDone);
    } catch (e) {
      if (context.mounted) showSnack(context, '${s.couldNotSave}: ${s.error(e)}', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final async = ref.watch(patientProvider(patientId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: CenterMessage(icon: Icons.error_outline, text: s.error(e))),
      data: (p) {
        if (p == null) {
          return Scaffold(
            appBar: AppBar(),
            body: CenterMessage(icon: Icons.person_off_outlined, text: s.patientNotFound),
          );
        }
        final weeks = p.weeksSinceSurgery;
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              actions: [
                IconButton.filledTonal(
                  tooltip: s.edit,
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  icon: const Icon(Icons.edit_outlined, color: LiraColors.green),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PatientWizardScreen(existing: p)),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'archive') _toggleArchive(context, ref, p);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'archive',
                      child: ListTile(
                        leading: Icon(p.active ? Icons.archive_outlined : Icons.unarchive_outlined),
                        title: Text(p.active ? s.archivePatient : s.unarchivePatient),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => showProgressSheet(context, patientId: p.id, lastPhase: p.phase),
              icon: const Icon(Icons.add_rounded),
              label: Text(s.addCheck, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            body: Column(children: [
              // ---- compact hero ----
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: HeroCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      NameAvatar(p.name, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                          Text(
                            [
                              '@${p.username}',
                              if (weeks != null) s.weeksAfterSurgery(weeks),
                            ].join(' · '),
                            style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 13),
                          ),
                        ]),
                      ),
                      InjuredLegChip(p.injuredLeg, onDark: true),
                    ]),
                    const SizedBox(height: 14),
                    PhaseBar(phase: p.phase, onDark: true),
                    if (p.active) ...[
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => SessionFlowScreen(patient: p)),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(s.startSessionFor),
                      ),
                    ],
                  ]),
                ),
              ),
              if (!p.active)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(children: [
                    const Icon(Icons.archive_outlined, size: 16, color: LiraColors.muted),
                    const SizedBox(width: 6),
                    Text(s.patientArchivedBanner, style: const TextStyle(color: LiraColors.muted)),
                  ]),
                ),

              // ---- tabs ----
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(color: LiraColors.green, borderRadius: BorderRadius.circular(12)),
                  labelColor: Colors.white,
                  unselectedLabelColor: LiraColors.muted,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                  tabs: [Tab(text: s.progress), Tab(text: s.file), Tab(text: s.sessions)],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    children: [ProgressView(patientId: p.id, lastPhase: p.phase)],
                  ),
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    children: [_FileTab(p)],
                  ),
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    children: [SessionTrends(patientId: p.id), SectionCard(child: SessionsList(patientId: p.id))],
                  ),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _FileTab extends StatelessWidget {
  const _FileTab(this.p);

  final Patient p;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final weeks = p.weeksSinceSurgery;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionCard(
        title: s.injuryAndSurgery,
        icon: Icons.healing_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InfoRow(s.injuredLeg, s.leg(p.injuredLeg)),
          InfoRow(s.injuryDate, formatDate(p.injuryDate)),
          InfoRow(s.howInjured, p.injuryCause == null ? s.dash : s.cause(p.injuryCause!)),
          InfoRow(s.surgeryDate, p.surgeryDate == null ? s.noSurgeryYet : formatDate(p.surgeryDate)),
          if (weeks != null) InfoRow(s.sinceSurgery, s.weeks(weeks)),
          InfoRow(s.surgeryType, p.graftType == null ? s.dash : s.graft(p.graftType!)),
          const SizedBox(height: 8),
          Text(s.associatedInjuries, style: const TextStyle(color: LiraColors.muted)),
          const SizedBox(height: 6),
          if (p.associatedInjuries.isEmpty)
            Text(s.none, style: const TextStyle(fontWeight: FontWeight.w600, color: LiraColors.greenDark))
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final a in p.associatedInjuries)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(12)),
                  child: Text(s.assoc(a),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: LiraColors.green)),
                ),
            ]),
        ]),
      ),
      SectionCard(
        title: s.restrictions,
        icon: Icons.sticky_note_2_outlined,
        child: Text(
          p.notes.isEmpty ? s.noNotes : p.notes,
          style: TextStyle(color: p.notes.isEmpty ? LiraColors.muted : LiraColors.greenDark, height: 1.5),
        ),
      ),
      SectionCard(
        title: s.platformPlan,
        icon: Icons.balance_rounded,
        child: TargetSplitBar(targetLeftPct: p.targetLeftPct, tolerancePct: p.tolerancePct),
      ),
      SectionCard(
        title: s.personalInfo,
        icon: Icons.badge_outlined,
        child: Column(children: [
          InfoRow(s.username, p.username, ltrValue: true),
          InfoRow(s.age, p.age?.toString() ?? s.dash),
          InfoRow(s.phone, (p.phone ?? '').isEmpty ? s.dash : p.phone!, ltrValue: true),
          InfoRow(s.dateAdded, formatDate(p.createdAt)),
          InfoRow(s.lastEdited, formatDate(p.updatedAt)),
        ]),
      ),
    ]);
  }
}
