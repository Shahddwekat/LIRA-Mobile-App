import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../common/ui.dart';

/// Session history of one patient. Used by both the therapist and the patient.
/// Sessions are written to patients/{id}/sessions by the session screen (next step).
class SessionsList extends ConsumerWidget {
  const SessionsList({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ref.watch(patientSessionsProvider(patientId)).when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('تعذّر تحميل الجلسات: $e', style: TextStyle(color: muted)),
          data: (sessions) {
            if (sessions.isEmpty) {
              return Text('ما في جلسات لسا', style: TextStyle(color: muted));
            }
            return Column(
              children: [
                for (final s in sessions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.fitness_center),
                    title: Text(formatDate((s['startedAt'] as Timestamp?)?.toDate())),
                    subtitle: Text(_subtitle(s)),
                  ),
              ],
            );
          },
        );
  }

  static String _subtitle(Map<String, dynamic> s) {
    final parts = <String>[];
    final dur = (s['durationS'] as num?)?.toInt();
    if (dur != null) parts.add('${dur ~/ 60}:${(dur % 60).toString().padLeft(2, '0')} دقيقة');
    final inTarget = (s['inTargetPct'] as num?)?.toInt();
    if (inTarget != null) parts.add('ضمن الهدف $inTarget%');
    final avgLeft = (s['avgLeftPct'] as num?)?.toDouble();
    if (avgLeft != null) parts.add('L ${avgLeft.toStringAsFixed(0)}% / R ${(100 - avgLeft).toStringAsFixed(0)}%');
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}
