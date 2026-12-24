import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models/patient.dart';
import '../common/change_password_dialog.dart';
import '../common/ui.dart';
import '../session/session_flow_screen.dart';
import '../session/station_settings_dialog.dart';
import 'patient_detail_screen.dart';
import 'patient_wizard_screen.dart';

/// Therapist home: all their patients, search, archive filter, add new.
class PatientsListScreen extends ConsumerStatefulWidget {
  const PatientsListScreen({super.key});

  @override
  ConsumerState<PatientsListScreen> createState() => _PatientsListScreenState();
}

class _PatientsListScreenState extends ConsumerState<PatientsListScreen> {
  String _query = '';
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final me = ref.watch(currentUserProvider).valueOrNull;
    final patientsAsync = ref.watch(myPatientsProvider);
    final all = patientsAsync.valueOrNull ?? const <Patient>[];
    final activeCount = all.where((p) => p.active).length;
    final archivedCount = all.length - activeCount;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientWizardScreen())),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.newPatient, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: CustomScrollView(slivers: [
          // ---- header ----
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: HeroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    NameAvatar(me?.name ?? '', size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.helloDoctor(me?.name.split(' ').first ?? ''),
                            style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 13)),
                        Text(s.myPatients,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                      ]),
                    ),
                    AccountMenu(
                      onDark: true,
                      onChangePassword: () => showChangePasswordDialog(context),
                      onSignOut: () => ref.read(authRepositoryProvider).signOut(),
                      onStationSettings: () => showStationSettings(context),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: StatTile(
                          onDark: true, icon: Icons.groups_rounded, value: '$activeCount', label: s.activePatients),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                          onDark: true, icon: Icons.archive_outlined, value: '$archivedCount', label: s.archived),
                    ),
                  ]),
                ]),
              ),
            ),
          ),

          // ---- search + filter ----
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: s.searchPatients,
                      prefixIcon: const Icon(Icons.search),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                if (archivedCount > 0) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text(s.archivedFilter(archivedCount)),
                    selected: _showArchived,
                    onSelected: (v) => setState(() => _showArchived = v),
                  ),
                ],
              ]),
            ),
          ),

          // ---- list ----
          ...patientsAsync.when<List<Widget>>(
            loading: () => [const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))],
            error: (e, _) => [
              SliverFillRemaining(
                child: CenterMessage(icon: Icons.error_outline, text: '${s.couldNotLoadPatients}\n${s.error(e)}'),
              ),
            ],
            data: (_) {
              final q = _query.trim().toLowerCase();
              final list = all
                  .where((p) => _showArchived || p.active)
                  .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.username.contains(q))
                  .toList();
              if (all.isEmpty) {
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: CenterMessage(icon: Icons.person_add_alt_1_outlined, text: s.noPatientsYet),
                  ),
                ];
              }
              if (list.isEmpty) {
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: CenterMessage(icon: Icons.search_off, text: s.noResults),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _PatientTile(list[i]),
                  ),
                ),
              ];
            },
          ),
        ]),
      ),
    );
  }
}

class _PatientTile extends StatelessWidget {
  const _PatientTile(this.p);

  final Patient p;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final weeks = p.weeksSinceSurgery;
    return Opacity(
      opacity: p.active ? 1 : 0.55,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => PatientDetailScreen(patientId: p.id)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              NameAvatar(p.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    InjuredLegChip(p.injuredLeg),
                    if (p.phase != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(20)),
                        child: Text(s.phaseShort(p.phase!),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: LiraColors.green)),
                      ),
                    if (p.lastFlexion != null)
                      Text('${p.lastFlexion}°', style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
                    if (p.phase == null && p.injuredLeg != InjuredLeg.none)
                      Text(s.targetShort(p.targetPct), style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
                    if (weeks != null)
                      Text('· ${s.weeksAfterSurgery(weeks)}',
                          style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
                    if (!p.active)
                      Text('· ${s.archived}', style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
                  ]),
                ]),
              ),
              if (p.active)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: FilledButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SessionFlowScreen(patient: p)),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(s.startSessionFor),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: LiraColors.green),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
