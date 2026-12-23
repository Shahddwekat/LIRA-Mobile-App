import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../data/models/patient.dart';
import '../common/change_password_dialog.dart';
import '../common/ui.dart';
import 'patient_detail_screen.dart';
import 'patient_form_screen.dart';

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
    final me = ref.watch(currentUserProvider).valueOrNull;
    final patientsAsync = ref.watch(myPatientsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('مرضاي'),
          if (me != null)
            Text('د. ${me.name}', style: Theme.of(context).textTheme.bodySmall),
        ]),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientFormScreen())),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('مريض جديد'),
      ),
      body: patientsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => CenterMessage(icon: Icons.error_outline, text: 'تعذّر تحميل المرضى\n$e'),
        data: (all) {
          final archivedCount = all.where((p) => !p.active).length;
          final q = _query.trim().toLowerCase();
          final list = all
              .where((p) => _showArchived || p.active)
              .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.username.contains(q))
              .toList();

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'ابحث بالاسم أو اسم المستخدم',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Text('${all.where((p) => p.active).length} مريض نشط',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const Spacer(),
                if (archivedCount > 0)
                  FilterChip(
                    label: Text('المؤرشفين ($archivedCount)'),
                    selected: _showArchived,
                    onSelected: (v) => setState(() => _showArchived = v),
                  ),
              ]),
            ),
            Expanded(
              child: all.isEmpty
                  ? const CenterMessage(
                      icon: Icons.groups_outlined,
                      text: 'ما في مرضى لسا.\nاضغط "مريض جديد" لتضيف أول مريض.',
                    )
                  : list.isEmpty
                      ? const CenterMessage(icon: Icons.search_off, text: 'ما في نتائج')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _PatientTile(list[i]),
                        ),
            ),
          ]);
        },
      ),
    );
  }
}

class _PatientTile extends StatelessWidget {
  const _PatientTile(this.p);

  final Patient p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = p.weeksSinceSurgery;
    return Opacity(
      opacity: p.active ? 1 : 0.55,
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: CircleAvatar(child: Text(p.name.isEmpty ? '?' : p.name.characters.first)),
          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              InjuredLegChip(p.injuredLeg),
              if (p.injuredLeg != InjuredLeg.none) Text('الهدف ${p.targetPct}%'),
              if (weeks != null) Text('· $weeks أسبوع بعد العملية'),
              if (!p.active) const Text('· مؤرشف'),
            ]),
          ),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => PatientDetailScreen(patientId: p.id)),
          ),
        ),
      ),
    );
  }
}
