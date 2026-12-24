import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../common/ui.dart';

/// One saved station session: measurement, motor, exercises and the therapist's note.
/// Read only, for both the therapist and the patient.
class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key, required this.session});

  /// The Firestore document data (patients/{id}/sessions/{sessionId}).
  final Map<String, dynamic> session;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final x = session;
    final started = (x['startedAt'] as Timestamp?)?.toDate();
    final dur = (x['durationS'] as num?)?.toInt();
    final leg = x['injuredLeg'] as String?;
    final measure = x['measure'] as Map<String, dynamic>?;
    final motor = x['motor'] as Map<String, dynamic>?;
    final exercises = ((x['exercises'] as List?) ?? const []).whereType<Map>().toList();
    final note = (x['note'] as String?)?.trim() ?? '';

    String mmss(int sec) => '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';
    String two(int v) => v.toString().padLeft(2, '0');

    // ---- header ----
    final header = HeroCard(
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(16)),
          child: const Icon(Icons.event_note_rounded, color: Colors.white),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(formatDate(started),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
            if (started != null)
              Text('${s.startTime}: ${two(started.hour)}:${two(started.minute)}',
                  style: TextStyle(color: Colors.white.withAlpha(190))),
          ]),
        ),
        if (dur != null)
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(mmss(dur),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
            Text(s.duration, style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 12)),
          ]),
      ]),
    );

    // ---- measurement ----
    Widget measureCard() {
      final l = (measure?['leftPct'] as num?)?.toDouble();
      final r = (measure?['rightPct'] as num?)?.toDouble();
      final kg = (measure?['totalKg'] as num?)?.toDouble();
      return SectionCard(
        title: s.measurement,
        icon: Icons.balance_rounded,
        child: l == null || r == null
            ? Text(s.notDone, style: const TextStyle(color: LiraColors.muted))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(children: [
                    _Side(label: 'L · ${s.leftFoot}', pct: l, color: LiraColors.left, injured: leg == 'L'),
                    const Spacer(),
                    _Side(label: 'R · ${s.rightFoot}', pct: r, color: LiraColors.right, injured: leg == 'R', end: true),
                  ]),
                ),
                const SizedBox(height: 10),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 14,
                      child: Row(children: [
                        Expanded(flex: (l * 10).round().clamp(1, 1000), child: Container(color: LiraColors.left)),
                        Expanded(flex: (r * 10).round().clamp(1, 1000), child: Container(color: LiraColors.right)),
                      ]),
                    ),
                  ),
                ),
                if (kg != null) ...[
                  const SizedBox(height: 10),
                  InfoRow(s.totalWeight, '${kg.toStringAsFixed(1)} ${s.kg}'),
                ],
              ]),
      );
    }

    // ---- motor ----
    Widget motorCard() {
      if (motor == null) {
        return SectionCard(
          title: s.stepMotor,
          icon: Icons.settings_input_component_rounded,
          child: Text(s.notDone, style: const TextStyle(color: LiraColors.muted)),
        );
      }
      final reps = (motor['reps'] as num?)?.toInt() ?? 0;
      final target = (motor['targetReps'] as num?)?.toInt();
      final maxA = (motor['maxAngleDeg'] as num?)?.round();
      final lo = (motor['romMinDeg'] as num?)?.toInt();
      final hi = (motor['romMaxDeg'] as num?)?.toInt();
      final speed = (motor['speedDegS'] as num?)?.toInt();
      final mDur = (motor['durationS'] as num?)?.toInt();
      return SectionCard(
        title: s.stepMotor,
        icon: Icons.settings_input_component_rounded,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: StatTile(icon: Icons.repeat_rounded, value: target == null ? '$reps' : '$reps / $target', label: s.reps)),
            const SizedBox(width: 10),
            Expanded(child: StatTile(icon: Icons.architecture_rounded, value: maxA == null ? '—' : '$maxA°', label: s.maxAngle)),
          ]),
          const SizedBox(height: 10),
          if (lo != null && hi != null) InfoRow(s.motionRange, '$lo° – $hi°', ltrValue: true),
          if (speed != null) InfoRow(s.speed, '$speed ${s.degPerSec}'),
          if (mDur != null) InfoRow(s.duration, mmss(mDur), ltrValue: true),
          InfoRow(s.howEnded, s.endedBy(motor['endedBy'] as String?)),
        ]),
      );
    }

    // ---- exercises ----
    Widget exercisesCard() => SectionCard(
          title: s.exercisesLabel,
          icon: Icons.videocam_outlined,
          child: exercises.isEmpty
              ? Text(s.notDone, style: const TextStyle(color: LiraColors.muted))
              : Column(children: [
                  for (final e in exercises) _ExerciseRow(e.cast<String, dynamic>()),
                ]),
        );

    // ---- note ----
    final noteCard = SectionCard(
      title: s.sessionNote,
      icon: Icons.edit_note_rounded,
      child: Text(note.isEmpty ? s.noNote : note,
          style: TextStyle(color: note.isEmpty ? LiraColors.muted : LiraColors.greenDark, height: 1.5)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.sessionDetails)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              header,
              const SizedBox(height: 12),
              _TwoCols(first: measureCard(), second: motorCard()),
              const SizedBox(height: 12),
              _TwoCols(first: exercisesCard(), second: noteCard),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.pct, required this.color, required this.injured, this.end = false});

  final String label;
  final double pct;
  final Color color;
  final bool injured;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        if (injured) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: LiraColors.danger, borderRadius: BorderRadius.circular(8)),
            child: Text(s.injuredTag, style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ]),
      Text('${pct.toStringAsFixed(1)}%', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
    ]);
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(this.e);

  final Map<String, dynamic> e;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final code = e['code'] as String? ?? '';
    final status = e['status'] as String?;
    final done = status == 'done';
    final hold = (e['holdS'] as num?)?.toInt();
    final reps = (e['reps'] as num?)?.toInt();
    final camera = e['source'] == 'camera';

    final value = !done
        ? (status == 'skipped' ? s.skip : s.notDone)
        : hold != null
            ? '$hold ${s.seconds}'
            : '${reps ?? 0} ${s.reps}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(
          done ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
          size: 20,
          color: done ? const Color(0xFF1E7A4E) : LiraColors.muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(s.exercise(code),
              style: TextStyle(fontWeight: FontWeight.w700, color: done ? LiraColors.greenDark : LiraColors.muted)),
        ),
        if (done)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(camera ? Icons.videocam_outlined : Icons.edit_outlined, size: 13, color: LiraColors.green),
                const SizedBox(width: 4),
                Text(camera ? s.byCamera : s.byHand, style: const TextStyle(fontSize: 11, color: LiraColors.green)),
              ]),
            ),
          ),
        Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: done ? LiraColors.greenDark : LiraColors.muted)),
      ]),
    );
  }
}

/// Side by side on a wide screen, stacked on a phone.
class _TwoCols extends StatelessWidget {
  const _TwoCols({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 760) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            first,
            const SizedBox(height: 12),
            second,
          ]);
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second),
          ]),
        );
      });
}
