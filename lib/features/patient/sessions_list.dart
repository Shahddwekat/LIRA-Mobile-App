import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../common/ui.dart';

/// Session history of one patient. Used by both the therapist and the patient.
/// Sessions are written to patients/{id}/sessions by the session screen (next step).
class SessionsList extends ConsumerWidget {
  const SessionsList({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    return ref.watch(patientSessionsProvider(patientId)).when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) =>
              Text('${s.couldNotLoadSessions}: ${s.error(e)}', style: const TextStyle(color: LiraColors.muted)),
          data: (sessions) {
            if (sessions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  const Icon(Icons.hourglass_empty_rounded, color: LiraColors.sage),
                  const SizedBox(width: 10),
                  Text(s.noSessionsYet, style: const TextStyle(color: LiraColors.muted)),
                ]),
              );
            }
            return Column(
              children: [
                for (final x in sessions)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.fitness_center_rounded, size: 18, color: LiraColors.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(formatDate((x['startedAt'] as Timestamp?)?.toDate()),
                              style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
                          Text(_subtitle(s, x), style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
                        ]),
                      ),
                    ]),
                  ),
              ],
            );
          },
        );
  }

  static String _subtitle(S s, Map<String, dynamic> x) {
    final parts = <String>[];
    final dur = (x['durationS'] as num?)?.toInt();
    if (dur != null) parts.add(s.minutes('${dur ~/ 60}:${(dur % 60).toString().padLeft(2, '0')}'));
    final inTarget = (x['inTargetPct'] as num?)?.toInt();
    if (inTarget != null) parts.add(s.inTarget(inTarget));
    final avgLeft = (x['avgLeftPct'] as num?)?.toDouble();
    if (avgLeft != null) parts.add('L ${avgLeft.toStringAsFixed(0)}% / R ${(100 - avgLeft).toStringAsFixed(0)}%');
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}
