import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/session_models.dart';
import 'session_controller.dart';

/// Moved unchanged from main.dart. Temporary session screen on mock data.
class DebugSessionScreen extends ConsumerWidget {
  const DebugSessionScreen({super.key});

  static const _config =
      SessionConfig(romMinDeg: 10, romMaxDeg: 60, assistPct: 40, targetReps: 10);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionControllerProvider);
    final ctrl = ref.read(sessionControllerProvider.notifier);
    final r = s.latest;
    String pct(double? v) => v == null ? '—' : '${v.toStringAsFixed(1)}%';

    return Scaffold(
      appBar: AppBar(title: const Text('LIRA debug')),
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Connection: ${s.connection.name}'),
            Text('Session: ${s.status.name}'),
            if (s.error != null)
              Text(s.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const Divider(),
            Text('Angle: ${r?.angleDeg.toStringAsFixed(1) ?? '—'}°'),
            Text('Force: ${r?.forceN.toStringAsFixed(1) ?? '—'} N'),
            Text('Reps: ${r?.reps ?? 0} / ${_config.targetReps}'),
            Text('Left ${pct(r?.leftPct)}   Right ${pct(r?.rightPct)}'),
            if (r?.leftPct != null)
              Text('Left + Right = ${(r!.leftPct! + r.rightPct!).toStringAsFixed(1)}'),
            Text('Front ${pct(r?.frontPct)}   Back ${pct(r?.backPct)}'),
            Text('Elapsed: ${s.elapsed.inSeconds}s'),
            if (s.summary != null) ...[
              const Divider(),
              Text('Summary: ${s.summary!.reps} reps, '
                  'max ${s.summary!.maxAngleDeg.toStringAsFixed(1)}°, '
                  'peak ${s.summary!.peakForceN.toStringAsFixed(0)} N, '
                  'avg left ${pct(s.summary!.avgLeftPct)}'),
            ],
            const SizedBox(height: 24),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                onPressed: s.canStart ? () => ctrl.start(_config) : null,
                child: const Text('Start'),
              ),
              OutlinedButton(
                onPressed: s.status == SessionStatus.running ? ctrl.stop : null,
                child: const Text('Stop'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: ctrl.estop,
                child: const Text('E-STOP'),
              ),
              TextButton(
                onPressed: s.isActive ? null : ctrl.reset,
                child: const Text('Reset'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
