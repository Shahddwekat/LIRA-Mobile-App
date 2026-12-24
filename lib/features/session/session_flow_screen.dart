import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/models/live_reading.dart';
import '../../data/models/patient.dart';
import '../../data/models/session_models.dart';
import '../common/ui.dart';
import 'balance_widgets.dart';
import 'session_controller.dart';

/// The station session, run by the therapist, in 4 steps:
///   1. Measure   – patient stands on the platform; L/R is captured when steady
///   2. Motor     – patient sits; the measurement is sent to the ESP and the motor runs
///   3. Exercises – patient exercises in front of the camera (camera analysis comes later)
///   4. Summary   – results + therapist note, saved to patients/{id}/sessions
class SessionFlowScreen extends ConsumerStatefulWidget {
  const SessionFlowScreen({super.key, required this.patient});

  final Patient patient;

  @override
  ConsumerState<SessionFlowScreen> createState() => _SessionFlowScreenState();
}

class _Captured {
  const _Captured(this.leftPct, this.totalKg);
  final double leftPct;
  final double totalKg;
  double get rightPct => 100 - leftPct;
}

enum _ExState { pending, done, skipped }

class _SessionFlowScreenState extends ConsumerState<SessionFlowScreen> {
  static const _exerciseCodes = ['full_stand', 'squat', 'sit_to_stand', 'seated'];
  static const _steadyWindow = Duration(seconds: 3);
  static const _steadyRange = 3.0; // L% may move at most 3 points in the window
  static const _motorReps = 10;

  final DateTime _startedAt = DateTime.now();
  int _step = 0;

  // step 1
  final _window = <(DateTime, double, double)>[]; // time, left %, total kg
  _Captured? _captured;

  // step 2
  SessionSummary? _motorSummary;
  SessionStatus? _motorEnd;

  // step 3
  final _ex = {for (final c in _exerciseCodes) c: _ExState.pending};
  final _exReps = {for (final c in _exerciseCodes) c: 10};

  // step 4
  final _note = TextEditingController();
  bool _saving = false;
  bool _saved = false;

  Patient get p => widget.patient;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final st = ref.read(sessionControllerProvider);
      if (!st.isActive) ref.read(sessionControllerProvider.notifier).reset();
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ step 1 logic

  void _onPlatformReading(LiveReading r) {
    if (_step != 0 || _captured != null) return;
    final left = r.leftPct;
    if (left == null) {
      _window.clear(); // stepped off: start over
      return;
    }
    final now = r.timestamp;
    _window.add((now, left, r.totalLoad));
    _window.removeWhere((e) => now.difference(e.$1) > _steadyWindow);
    final span = now.difference(_window.first.$1);
    if (span < _steadyWindow - const Duration(milliseconds: 200)) return;
    final lefts = _window.map((e) => e.$2);
    final range = lefts.reduce(math.max) - lefts.reduce(math.min);
    if (range <= _steadyRange) {
      final avgLeft = lefts.reduce((a, b) => a + b) / _window.length;
      final avgKg = _window.map((e) => e.$3).reduce((a, b) => a + b) / _window.length;
      setState(() => _captured = _Captured(avgLeft, avgKg));
    }
  }

  /// 0..1 how far the steady window has filled (for the progress ring).
  double get _steadyProgress {
    if (_window.isEmpty) return 0;
    final span = _window.last.$1.difference(_window.first.$1);
    return (span.inMilliseconds / _steadyWindow.inMilliseconds).clamp(0.0, 1.0);
  }

  // ------------------------------------------------------------ step 2 logic

  Future<void> _startMotor() async {
    final c = _captured;
    if (c == null) return;
    final ctrl = ref.read(sessionControllerProvider.notifier);
    ctrl.reset();
    setState(() {
      _motorSummary = null;
      _motorEnd = null;
    });
    await ctrl.start(SessionConfig(
      romMinDeg: 10,
      romMaxDeg: 60,
      assistPct: 40,
      targetReps: _motorReps,
      leftPct: c.leftPct,
      rightPct: c.rightPct,
      injuredLeg: p.injuredLeg.code,
    ));
  }

  // ------------------------------------------------------------ save

  Map<String, dynamic> _buildRecord() {
    final c = _captured;
    final m = _motorSummary;
    return {
      'type': 'station',
      'startedAt': Timestamp.fromDate(_startedAt),
      'durationS': DateTime.now().difference(_startedAt).inSeconds,
      'injuredLeg': p.injuredLeg.code,
      'measure': c == null
          ? null
          : {
              'leftPct': double.parse(c.leftPct.toStringAsFixed(1)),
              'rightPct': double.parse(c.rightPct.toStringAsFixed(1)),
              'totalKg': double.parse(c.totalKg.toStringAsFixed(1)),
            },
      'motor': m == null
          ? null
          : {
              'reps': m.reps,
              'maxAngleDeg': double.parse(m.maxAngleDeg.toStringAsFixed(1)),
              'peakForceN': m.peakForceN.round(),
              'durationS': m.duration.inSeconds,
              'endedBy': _motorEnd?.name,
            },
      'exercises': [
        for (final code in _exerciseCodes)
          {
            'code': code,
            'status': _ex[code]!.name,
            if (_ex[code] == _ExState.done) 'reps': _exReps[code],
          },
      ],
      'note': _note.text.trim(),
      'createdBy': ref.read(currentUserProvider).valueOrNull?.uid,
    };
  }

  Future<void> _save() async {
    final s = S.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(patientRepositoryProvider).addSession(p.id, _buildRecord());
      _saved = true;
      if (!mounted) return;
      showSnack(context, s.sessionSaved);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, '${s.sessionNotSaved}: ${s.error(e)}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmLeave() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.discardSessionQ),
        content: Text(s.discardSessionBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: LiraColors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 44),
            ),
            child: Text(s.discard),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final st = ref.read(sessionControllerProvider);
    if (st.isActive) await ref.read(sessionControllerProvider.notifier).estop();
    _saved = true; // allow the pop
    if (mounted) Navigator.pop(context);
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);

    // platform feed for step 1
    ref.listen<AsyncValue<LiveReading>>(liveReadingProvider, (_, next) {
      final r = next.valueOrNull;
      if (r != null) _onPlatformReading(r);
    });
    // motor end for step 2
    ref.listen<SessionState>(sessionControllerProvider, (prev, next) {
      final ended = next.status == SessionStatus.completed ||
          next.status == SessionStatus.estopped ||
          next.status == SessionStatus.error;
      if (prev?.isActive == true && ended) {
        setState(() {
          _motorSummary = next.summary;
          _motorEnd = next.status;
        });
      }
    });

    final motor = ref.watch(sessionControllerProvider);
    final conn = ref.watch(stationConnectionProvider).valueOrNull ?? motor.connection;
    final live = ref.watch(liveReadingProvider).valueOrNull;
    final steps = [s.stepMeasure, s.stepMotor, s.stepExercises, s.stepSummary];

    final canContinue = switch (_step) {
      0 => _captured != null,
      1 => _motorEnd != null && !motor.isActive,
      2 => true,
      _ => false,
    };

    return PopScope(
      canPop: _saved || (_captured == null && !motor.isActive),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.newSession),
            Text(p.name, style: const TextStyle(fontSize: 13, color: LiraColors.muted, fontWeight: FontWeight.w500)),
          ]),
          actions: [
            _ConnectionPill(conn),
            const SizedBox(width: 8),
            if (motor.isActive)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton.icon(
                  onPressed: () => ref.read(sessionControllerProvider.notifier).estop(),
                  icon: const Icon(Icons.pan_tool_rounded),
                  label: Text(s.emergencyStop),
                  style: FilledButton.styleFrom(
                    backgroundColor: LiraColors.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(64, 44),
                  ),
                ),
              ),
          ],
        ),
        body: Column(children: [
          _StepHeader(steps: steps, current: _step),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    switch (_step) {
                      0 => _measureStep(s, live),
                      1 => _motorStep(s, motor),
                      2 => _exercisesStep(s),
                      _ => _summaryStep(s),
                    },
                  ],
                ),
              ),
            ),
          ),
          // ---- bottom buttons ----
          SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Row(children: [
                    if (_step > 0 && !motor.isActive)
                      OutlinedButton(
                        onPressed: () => setState(() => _step--),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(120, 52)),
                        child: Text(s.back),
                      ),
                    const Spacer(),
                    if (_step < 3)
                      FilledButton(
                        onPressed: canContinue ? () => setState(() => _step++) : null,
                        style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                        child: Text(s.continueLabel),
                      )
                    else
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(s.saveSession),
                        style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- step 1 UI

  Widget _measureStep(S s, LiveReading? live) {
    final c = _captured;
    final left = c?.leftPct ?? live?.leftPct;
    final onPlatform = live?.leftPct != null;

    final feet = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PlatformView(
          leftPct: left ?? 50,
          active: left != null,
          emptyText: c == null && !onPlatform ? s.waitingForPatient : null,
        ),
        const SizedBox(height: 12),
        _LrNumbers(left: left, injured: p.injuredLeg),
      ]),
    );

    final status = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Instruction(icon: Icons.accessibility_new_rounded, text: s.measureInstruction),
        const SizedBox(height: 20),
        if (c == null) ...[
          Center(
            child: SizedBox(
              width: 120,
              height: 120,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: onPlatform ? _steadyProgress : 0,
                    strokeWidth: 10,
                    backgroundColor: LiraColors.mint,
                    color: LiraColors.green,
                  ),
                ),
                Icon(onPlatform ? Icons.hourglass_top_rounded : Icons.directions_walk_rounded,
                    size: 36, color: LiraColors.green),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Text(onPlatform ? s.measuring : s.waitingForPatient,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFE3F3EC), borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF1E7A4E)),
                const SizedBox(width: 8),
                Text(s.captured, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E7A4E))),
              ]),
              const SizedBox(height: 12),
              if (p.injuredLeg != InjuredLeg.none)
                InfoRow(
                  s.injuredCarries,
                  '${(p.injuredLeg == InjuredLeg.left ? c.leftPct : c.rightPct).toStringAsFixed(1)}%',
                ),
              InfoRow('L / R', '${c.leftPct.toStringAsFixed(1)} / ${c.rightPct.toStringAsFixed(1)}', ltrValue: true),
              InfoRow(s.totalWeight, '${c.totalKg.toStringAsFixed(1)} ${s.kg}'),
            ]),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _captured = null;
              _window.clear();
            }),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(s.measureAgain),
          ),
        ],
      ]),
    );

    return _TwoColumns(first: feet, second: status);
  }

  // ---------------------------------------------------------------- step 2 UI

  Widget _motorStep(S s, SessionState m) {
    final r = m.latest;
    final running = m.isActive;
    final c = _captured!;
    final done = _motorEnd != null && !running;
    final sum = done ? _motorSummary : null;

    final left = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Instruction(icon: Icons.event_seat_rounded, text: s.motorInstruction),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.measurement, style: const TextStyle(color: LiraColors.muted, fontSize: 12)),
            const SizedBox(height: 4),
            _LrNumbers(left: c.leftPct, injured: p.injuredLeg, small: true),
          ]),
        ),
        const SizedBox(height: 16),
        if (!running && !done)
          FilledButton.icon(
            onPressed: m.canStart ? _startMotor : null,
            icon: const Icon(Icons.send_rounded),
            label: Text(m.connection == ConnectionStatus.connected ? s.sendAndStart : s.stationNotConnected),
          ),
        if (running)
          OutlinedButton.icon(
            onPressed: () => ref.read(sessionControllerProvider.notifier).stop(),
            icon: const Icon(Icons.stop_rounded),
            label: Text(s.stopMotor),
          ),
        if (done)
          OutlinedButton.icon(
            onPressed: _startMotor,
            icon: const Icon(Icons.replay_rounded),
            label: Text(s.restart),
          ),
        if (m.error != null) ...[
          const SizedBox(height: 8),
          Text(m.error!, style: const TextStyle(color: LiraColors.danger)),
        ],
      ]),
    );

    final angle = r?.angleDeg ?? 0;
    final reps = sum?.reps ?? (r?.reps ?? 0);
    final right = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(
            running ? Icons.sync_rounded : (done ? Icons.check_circle_rounded : Icons.pause_circle_outline),
            color: running ? LiraColors.green : (done ? const Color(0xFF1E7A4E) : LiraColors.muted),
          ),
          const SizedBox(width: 8),
          Text(
            running
                ? s.motorRunning
                : done
                    ? (_motorEnd == SessionStatus.completed ? s.motorDone : s.motorStopped)
                    : s.stepMotor,
            style: const TextStyle(fontWeight: FontWeight.w800, color: LiraColors.greenDark),
          ),
          const Spacer(),
          Text(_mmss(m.elapsed.inSeconds),
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
        ]),
        const SizedBox(height: 16),
        Center(
          child: SizedBox(
            width: 170,
            height: 170,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: (reps / _motorReps).clamp(0.0, 1.0),
                  strokeWidth: 14,
                  strokeCap: StrokeCap.round,
                  backgroundColor: LiraColors.mint,
                  color: LiraColors.green,
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$reps / $_motorReps',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
                Text(s.reps, style: const TextStyle(color: LiraColors.muted)),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: StatTile(
              icon: Icons.architecture_rounded,
              value: sum != null ? '${sum.maxAngleDeg.round()}°' : '${angle.round()}°',
              label: sum != null ? s.maxAngle : s.kneeAngle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StatTile(
              icon: Icons.fitness_center_rounded,
              value: sum != null ? '${sum.peakForceN.round()} N' : '${(r?.forceN ?? 0).round()} N',
              label: s.force,
            ),
          ),
        ]),
      ]),
    );

    return _TwoColumns(first: left, second: right);
  }

  // ---------------------------------------------------------------- step 3 UI

  Widget _exercisesStep(S s) {
    final doneCount = _ex.values.where((v) => v == _ExState.done).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Instruction(icon: Icons.videocam_outlined, text: s.exercisesInstruction),
          const SizedBox(height: 8),
          Text(s.exercisesDone(doneCount, _exerciseCodes.length),
              style: const TextStyle(color: LiraColors.muted, fontWeight: FontWeight.w600)),
        ]),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth > 700;
        final cards = [for (final code in _exerciseCodes) _exerciseCard(s, code)];
        if (!wide) {
          return Column(children: [
            for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card),
          ]);
        }
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final card in cards) SizedBox(width: (c.maxWidth - 12) / 2, child: card),
        ]);
      }),
    ]);
  }

  Widget _exerciseCard(S s, String code) {
    final state = _ex[code]!;
    final done = state == _ExState.done;
    final skipped = state == _ExState.skipped;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFE3F3EC) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: done ? const Color(0xFF9FD3B8) : Colors.transparent, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(14)),
            child: Icon(_exerciseIcon(code), color: LiraColors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(s.exercise(code),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: skipped ? LiraColors.muted : LiraColors.greenDark,
                  decoration: skipped ? TextDecoration.lineThrough : null,
                )),
          ),
          if (done) const Icon(Icons.check_circle_rounded, color: Color(0xFF1E7A4E)),
        ]),
        const SizedBox(height: 10),
        Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: LiraColors.mint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: LiraColors.border),
          ),
          child: Text(s.cameraSoon, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Text(s.reps, style: const TextStyle(color: LiraColors.muted)),
          const Spacer(),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: _exReps[code]! > 1 ? () => setState(() => _exReps[code] = _exReps[code]! - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 40,
            child: Text('${_exReps[code]}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _exReps[code] = _exReps[code]! + 1),
            icon: const Icon(Icons.add),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          TextButton(
            onPressed: () => setState(() => _ex[code] = skipped ? _ExState.pending : _ExState.skipped),
            child: Text(skipped ? s.restart : s.skip),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: () => setState(() => _ex[code] = done ? _ExState.pending : _ExState.done),
            icon: Icon(done ? Icons.undo_rounded : Icons.check_rounded),
            label: Text(done ? s.restart : s.markDone),
            style: FilledButton.styleFrom(
              minimumSize: const Size(110, 44),
              backgroundColor: done ? Colors.white : null,
            ),
          ),
        ]),
      ]),
    );
  }

  static IconData _exerciseIcon(String code) => switch (code) {
        'full_stand' => Icons.accessibility_new_rounded,
        'squat' => Icons.airline_seat_legroom_normal_rounded,
        'sit_to_stand' => Icons.chair_alt_rounded,
        _ => Icons.event_seat_rounded,
      };

  // ---------------------------------------------------------------- step 4 UI

  Widget _summaryStep(S s) {
    final c = _captured;
    final m = _motorSummary;
    final measureCard = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(icon: Icons.balance_rounded, text: s.measurement),
        const SizedBox(height: 10),
        if (c != null) ...[
          _LrNumbers(left: c.leftPct, injured: p.injuredLeg, small: true),
          const SizedBox(height: 8),
          InfoRow(s.totalWeight, '${c.totalKg.toStringAsFixed(1)} ${s.kg}'),
        ] else
          Text(s.notDone, style: const TextStyle(color: LiraColors.muted)),
      ]),
    );
    final motorCard = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(icon: Icons.settings_input_component_rounded, text: s.stepMotor),
        const SizedBox(height: 10),
        if (m != null) ...[
          InfoRow(s.reps, '${m.reps} / $_motorReps'),
          InfoRow(s.maxAngle, '${m.maxAngleDeg.round()}°'),
          InfoRow(s.force, '${m.peakForceN.round()} N'),
          InfoRow(s.duration, _mmss(m.duration.inSeconds)),
          if (_motorEnd == SessionStatus.estopped) InfoRow(s.motorStopped, s.emergencyStop),
        ] else
          Text(s.notDone, style: const TextStyle(color: LiraColors.muted)),
      ]),
    );
    final exCard = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(icon: Icons.videocam_outlined, text: s.exercisesLabel),
        const SizedBox(height: 10),
        for (final code in _exerciseCodes)
          InfoRow(
            s.exercise(code),
            switch (_ex[code]!) {
              _ExState.done => '✓ ${_exReps[code]} ${s.reps}',
              _ExState.skipped => s.skip,
              _ExState.pending => s.notDone,
            },
          ),
      ]),
    );
    final noteCard = _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Title(icon: Icons.edit_note_rounded, text: s.sessionNote),
        const SizedBox(height: 10),
        TextField(
          controller: _note,
          minLines: 4,
          maxLines: 8,
          decoration: InputDecoration(hintText: s.sessionNoteHint, fillColor: LiraColors.mint),
        ),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _TwoColumns(first: measureCard, second: motorCard),
      const SizedBox(height: 12),
      _TwoColumns(first: exCard, second: noteCard),
    ]);
  }

  static String _mmss(int sec) =>
      '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';
}

// ===========================================================================
// Small building blocks
// ===========================================================================

/// Two panels side by side on wide screens, stacked on phones.
class _TwoColumns extends StatelessWidget {
  const _TwoColumns({required this.first, required this.second});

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

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: child,
      );
}

class _Title extends StatelessWidget {
  const _Title({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 20, color: LiraColors.green),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
      ]);
}

/// The one instruction for the current step, big and clear.
class _Instruction extends StatelessWidget {
  const _Instruction({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: LiraColors.peach, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: LiraColors.onPeach),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: LiraColors.greenDark, height: 1.4)),
        ),
      ]);
}

/// L % and R % side by side; the injured side gets a tag.
class _LrNumbers extends StatelessWidget {
  const _LrNumbers({required this.left, required this.injured, this.small = false});

  final double? left;
  final InjuredLeg injured;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget side(String label, double? v, Color color, bool isInjured, CrossAxisAlignment a) => Column(
          crossAxisAlignment: a,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
              if (isInjured) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: LiraColors.danger, borderRadius: BorderRadius.circular(8)),
                  child: Text(s.injuredTag,
                      style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ],
            ]),
            Text(v == null ? '--' : '${v.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: small ? 24 : 34, fontWeight: FontWeight.w800, color: color, height: 1.15)),
          ],
        );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        side('L · ${s.leftFoot}', left, LiraColors.left, injured == InjuredLeg.left, CrossAxisAlignment.start),
        const Spacer(),
        side('R · ${s.rightFoot}', left == null ? null : 100 - left!, LiraColors.right, injured == InjuredLeg.right,
            CrossAxisAlignment.end),
      ]),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.steps, required this.current});

  final List<String> steps;
  final int current;

  @override
  Widget build(BuildContext context) => Container(
        color: LiraColors.mint,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Row(children: [
              for (var i = 0; i < steps.length; i++) ...[
                Expanded(
                  child: Row(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < current
                            ? LiraColors.green
                            : i == current
                                ? LiraColors.peach
                                : Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: i < current
                          ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                          : Text('${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: i == current ? LiraColors.onPeach : LiraColors.muted,
                              )),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        steps[i],
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: i == current ? FontWeight.w800 : FontWeight.w500,
                          color: i <= current ? LiraColors.greenDark : LiraColors.muted,
                        ),
                      ),
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          color: i < current ? LiraColors.green : LiraColors.sageLight,
                        ),
                      ),
                  ]),
                ),
              ],
            ]),
          ),
        ),
      );
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill(this.c);

  final ConnectionStatus c;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (text, color) = switch (c) {
      ConnectionStatus.connected => (s.stationConnected, const Color(0xFF1E7A4E)),
      ConnectionStatus.connecting => (s.stationConnecting, const Color(0xFFB8613A)),
      ConnectionStatus.disconnected => (s.stationDisconnected, LiraColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 9, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
