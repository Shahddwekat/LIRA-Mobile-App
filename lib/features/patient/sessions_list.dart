import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../common/ui.dart';
import '../therapist/progress_widgets.dart';
import 'session_detail_screen.dart';

/// Session history of one patient. Used by both the therapist and the patient.
/// Sessions are written to patients/{id}/sessions by the station session screen.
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
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: LiraColors.mint,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => SessionDetailScreen(session: x)),
                        ),
                        child: Padding(
                    padding: const EdgeInsets.all(12),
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
                          if ((x['note'] as String?)?.isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text('“${x['note']}”',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: LiraColors.greenDark, fontSize: 13)),
                            ),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: LiraColors.sage),
                    ]),
                        ),
                      ),
                    ),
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
    final measure = x['measure'] as Map<String, dynamic>?;
    final avgLeft = (measure?['leftPct'] as num?)?.toDouble() ?? (x['avgLeftPct'] as num?)?.toDouble();
    if (avgLeft != null) parts.add('L ${avgLeft.toStringAsFixed(0)}% / R ${(100 - avgLeft).toStringAsFixed(0)}%');
    final motor = x['motor'] as Map<String, dynamic>?;
    final reps = (motor?['reps'] as num?)?.toInt();
    if (reps != null) parts.add('${s.reps} $reps');
    final maxAngle = (motor?['maxAngleDeg'] as num?)?.round();
    if (maxAngle != null) parts.add('$maxAngle°');
    final ex = x['exercises'] as List?;
    if (ex != null && ex.isNotEmpty) {
      final done = ex.where((e) => e is Map && e['status'] == 'done').length;
      parts.add(s.exercisesDone(done, ex.length));
    }
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}

/// Charts of the station sessions: weight on the injured leg and max knee angle.
class SessionTrends extends ConsumerWidget {
  const SessionTrends({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final sessions = ref.watch(patientSessionsProvider(patientId)).valueOrNull ?? const [];

    final share = <(DateTime, double)>[];
    final angle = <(DateTime, double)>[];
    for (final x in sessions) {
      final at = (x['startedAt'] as Timestamp?)?.toDate();
      if (at == null) continue;
      final m = x['measure'] as Map<String, dynamic>?;
      final leg = x['injuredLeg'] as String?;
      if (m != null && (leg == 'L' || leg == 'R')) {
        final v = (m[leg == 'L' ? 'leftPct' : 'rightPct'] as num?)?.toDouble();
        if (v != null) share.add((at, v));
      }
      final a = ((x['motor'] as Map<String, dynamic>?)?['maxAngleDeg'] as num?)?.toDouble();
      if (a != null) angle.add((at, a));
    }
    share.sort((a, b) => a.$1.compareTo(b.$1));
    angle.sort((a, b) => a.$1.compareTo(b.$1));

    if (share.length < 2 && angle.length < 2) {
      return sessions.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(s.needTwoSessions, style: const TextStyle(color: LiraColors.muted)),
            );
    }

    Widget chart(String title, List<(DateTime, double)> pts, double minY, double maxY, Color color, String unit) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SectionCard(
            title: title,
            icon: Icons.show_chart_rounded,
            child: LineChart(points: pts, minY: minY, maxY: maxY, color: color, unit: unit),
          ),
        );

    double top(List<(DateTime, double)> p, double floor) =>
        p.isEmpty ? floor : math.max(floor, (p.map((e) => e.$2).reduce(math.max) / 10).ceil() * 10.0 + 10);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s.acrossSessions,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
      ),
      if (share.length >= 2) chart(s.injuredShare, share, 0, 60, LiraColors.right, '%'),
      if (angle.length >= 2) chart(s.maxAngleOverSessions, angle, 0, top(angle, 90), LiraColors.green, '°'),
    ]);
  }
}
