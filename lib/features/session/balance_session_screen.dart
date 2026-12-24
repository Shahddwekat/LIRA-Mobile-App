import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/models/patient.dart';
import '../../data/models/session_models.dart';
import '../../data/repositories/mock_station_repository.dart';
import '../common/ui.dart';
import 'balance_widgets.dart';
import 'session_controller.dart';

/// Live balance session, same idea as the ESP dashboard:
/// platform with feet, L/R split vs. the patient's target, verdict, 30 s chart,
/// timer, 30 s challenge, vibration when off target. The summary is saved to
/// patients/{id}/sessions when the session ends.
class BalanceSessionScreen extends ConsumerStatefulWidget {
  const BalanceSessionScreen({super.key, required this.patient});

  final Patient patient;

  @override
  ConsumerState<BalanceSessionScreen> createState() => _BalanceSessionScreenState();
}

class _BalanceSessionScreenState extends ConsumerState<BalanceSessionScreen> {
  static const _histCapacity = 150; // 150 points x 200 ms = 30 s
  static const _challengeTotal = 30.0;

  // Balance session settings sent to the station. The knee motor isn't used here,
  // so reps are set very high and the session only ends when "Stop" is pressed.
  static const _config = SessionConfig(romMinDeg: 10, romMaxDeg: 60, assistPct: 0, targetReps: 1000000);

  final _hist = <double>[];
  DateTime? _lastSample;
  DateTime? _lastTick;
  int _activeMs = 0;
  int _inZoneMs = 0;
  double _maxDev = 0;
  double _sumLeft = 0;
  int _nLeft = 0;
  DateTime? _outSince;
  DateTime? _lastAlert;

  bool _challengeOn = false;
  bool _challengeDone = false;
  double _challengeS = 0;
  bool _lastInZone = false;

  bool _finished = false;
  bool _leaving = false;

  Patient get p => widget.patient;
  int get _targetLeft => p.targetLeftPct;
  int get _tol => p.tolerancePct;

  @override
  void initState() {
    super.initState();
    // Start from a clean state if an earlier session is still shown.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final st = ref.read(sessionControllerProvider);
      if (!st.isActive) ref.read(sessionControllerProvider.notifier).reset();
    });
  }

  // ---------------------------------------------------------------- tracking

  void _resetStats() {
    _hist.clear();
    _lastSample = null;
    _lastTick = null;
    _activeMs = 0;
    _inZoneMs = 0;
    _maxDev = 0;
    _sumLeft = 0;
    _nLeft = 0;
    _outSince = null;
    _lastAlert = null;
    _challengeOn = false;
    _challengeDone = false;
    _challengeS = 0;
    _finished = false;
  }

  void _onReading(SessionState st) {
    final r = st.latest;
    if (r == null || st.status != SessionStatus.running) return;
    final now = r.timestamp;
    final dt = _lastTick == null ? 0 : now.difference(_lastTick!).inMilliseconds.clamp(0, 1000);
    _lastTick = now;

    final left = r.leftPct; // null = nobody on the platform
    final active = left != null;
    final inZone = left != null && (left - _targetLeft).abs() <= _tol;
    _lastInZone = inZone;

    if (left != null) {
      _activeMs += dt;
      if (inZone) _inZoneMs += dt;
      final dev = (left - _targetLeft).abs();
      if (dev > _maxDev) _maxDev = dev;
      _sumLeft += left;
      _nLeft++;
      if (_lastSample == null || now.difference(_lastSample!).inMilliseconds >= 200) {
        _lastSample = now;
        _hist.add(left);
        if (_hist.length > _histCapacity) _hist.removeAt(0);
      }
    }

    // Vibrate + beep when off target for more than 2 s (again every 3 s).
    if (active && !inZone) {
      _outSince ??= now;
      if (now.difference(_outSince!).inMilliseconds > 2000 &&
          (_lastAlert == null || now.difference(_lastAlert!).inMilliseconds > 3000)) {
        _lastAlert = now;
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
      }
    } else {
      _outSince = null;
    }

    // Challenge: fills while on target, drains while off.
    if (_challengeOn && !_challengeDone) {
      _challengeS = inZone ? _challengeS + dt / 1000 : (_challengeS - dt / 1000).clamp(0, _challengeTotal);
      if (_challengeS >= _challengeTotal) {
        _challengeS = _challengeTotal;
        _challengeDone = true;
        HapticFeedback.mediumImpact();
      }
    }
  }

  Future<void> _start() async {
    final ctrl = ref.read(sessionControllerProvider.notifier);
    ctrl.reset();
    setState(_resetStats);
    await ctrl.start(_config);
  }

  Future<void> _stop() => ref.read(sessionControllerProvider.notifier).stop();

  Future<void> _estop() => ref.read(sessionControllerProvider.notifier).estop();

  /// Called once when the session ends (stop, e-stop, or lost connection).
  Future<void> _finish(SessionState st) async {
    if (_finished) return;
    _finished = true;
    final s = S.of(context);
    final repo = ref.read(patientRepositoryProvider);
    final summary = <String, dynamic>{
      'startedAt': Timestamp.fromDate(st.startedAt ?? DateTime.now()),
      'durationS': st.elapsed.inSeconds,
      'inTargetPct': _activeMs > 0 ? (100 * _inZoneMs / _activeMs).round() : null,
      'avgLeftPct': _nLeft > 0 ? double.parse((_sumLeft / _nLeft).toStringAsFixed(1)) : null,
      'maxDevPct': double.parse(_maxDev.toStringAsFixed(1)),
      'targetLeftPct': _targetLeft,
      'tolerancePct': _tol,
      'injuredLeg': p.injuredLeg.code,
      'challengeCompleted': _challengeDone,
      'endedBy': st.status.name, // completed / estopped / error
    };

    bool saved = true;
    try {
      await repo.addSession(p.id, summary);
    } catch (_) {
      saved = false;
    }
    if (!mounted || _leaving) return;
    showSnack(context, saved ? s.sessionSaved : s.sessionNotSaved, error: !saved);
    _showSummary(summary);
  }

  void _showSummary(Map<String, dynamic> m) {
    final s = S.of(context);
    final dur = (m['durationS'] as int);
    final avg = m['avgLeftPct'] as double?;
    final inTarget = m['inTargetPct'] as int?;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LiraColors.mint,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.sessionSummary,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: StatTile(icon: Icons.timer_outlined, value: _mmss(dur), label: s.duration)),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.track_changes_rounded,
                  value: inTarget == null ? '—' : '$inTarget%',
                  label: s.timeInTarget,
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: StatTile(
                  icon: Icons.balance_rounded,
                  value: avg == null ? '—' : '${avg.round()} / ${(100 - avg).round()}',
                  label: s.avgSplit,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.swap_horiz_rounded,
                  value: '${(m['maxDevPct'] as double).round()}%',
                  label: s.maxOffTarget,
                ),
              ),
            ]),
            if (m['challengeCompleted'] == true) ...[
              const SizedBox(height: 10),
              StatTile(icon: Icons.emoji_events_rounded, value: '🏆', label: s.challengeCompleted),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(s.close)),
          ]),
        ),
      ),
    );
  }

  static String _mmss(int sec) =>
      '${(sec ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';

  Future<void> _confirmLeave() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.leaveSessionQ),
        content: Text(s.leaveSessionBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            child: Text(s.endAndLeave),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _leaving = true;
    await _stop(); // _finish() saves the summary
    if (mounted) Navigator.pop(context);
  }

  // ------------------------------------------------------------------- build

  ({String text, String sub, Color bg, Color fg}) _verdict(S s, double? left, bool running) {
    if (!running) return (text: s.pressStart, sub: '', bg: Colors.white, fg: LiraColors.muted);
    if (left == null) return (text: s.stepOnPlatform, sub: '', bg: Colors.white, fg: LiraColors.muted);
    final dev = left - _targetLeft;
    final ad = dev.abs();
    final sub = s.offTarget(ad.toStringAsFixed(1));
    if (ad <= _tol) {
      return (text: s.greatInTarget, sub: sub, bg: const Color(0xFFE3F3EC), fg: const Color(0xFF1E7A4E));
    }
    final needMoreLeft = dev < 0;
    final String text;
    if (p.injuredLeg == InjuredLeg.none) {
      text = s.moreOn(needMoreLeft ? s.leftFoot : s.rightFoot);
    } else {
      final injuredIsLeft = p.injuredLeg == InjuredLeg.left;
      text = needMoreLeft == injuredIsLeft ? s.moreOnInjured : s.lessOnInjured;
    }
    final strong = ad > _tol + 10;
    return (
      text: text,
      sub: sub,
      bg: strong ? const Color(0xFFFBE4E1) : const Color(0xFFFFF0E3),
      fg: strong ? LiraColors.danger : const Color(0xFFB8613A),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);

    ref.listen<SessionState>(sessionControllerProvider, (prev, next) {
      if (next.latest != null && next.latest!.timestamp != prev?.latest?.timestamp) _onReading(next);
      final wasRunning = prev?.status == SessionStatus.running || prev?.status == SessionStatus.stopping;
      final ended = next.status == SessionStatus.completed ||
          next.status == SessionStatus.estopped ||
          next.status == SessionStatus.error;
      if (wasRunning && ended) _finish(next);
    });

    final st = ref.watch(sessionControllerProvider);
    final isMock = ref.watch(stationRepositoryProvider) is MockStationRepository;
    final running = st.status == SessionStatus.running;
    final left = running ? st.latest?.leftPct : null;
    final verdict = _verdict(s, left, running);

    final (connText, connColor) = switch (st.connection) {
      ConnectionStatus.connected => (s.stationConnected, const Color(0xFF1E7A4E)),
      ConnectionStatus.connecting => (s.stationConnecting, const Color(0xFFB8613A)),
      ConnectionStatus.disconnected => (s.stationDisconnected, LiraColors.danger),
    };

    return PopScope(
      canPop: !st.isActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.balanceSession),
          actions: [
            Container(
              margin: const EdgeInsetsDirectional.only(end: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 9, color: connColor),
                const SizedBox(width: 6),
                Text(connText, style: TextStyle(fontSize: 12, color: connColor, fontWeight: FontWeight.w600)),
              ]),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (isMock)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                const Icon(Icons.science_outlined, size: 16, color: LiraColors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(s.demoData, style: const TextStyle(fontSize: 12, color: LiraColors.muted))),
              ]),
            ),

          // ---- live platform ----
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PlatformView(
                leftPct: left ?? 50,
                active: left != null,
                emptyText: running && left == null ? s.stepOnPlatform : null,
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(children: [
                  _FootNumber(
                    label: 'L · ${s.leftFoot}',
                    value: left,
                    color: LiraColors.left,
                    injured: p.injuredLeg == InjuredLeg.left,
                    align: CrossAxisAlignment.start,
                  ),
                  const Spacer(),
                  _FootNumber(
                    label: 'R · ${s.rightFoot}',
                    value: left == null ? null : 100 - left,
                    color: LiraColors.right,
                    injured: p.injuredLeg == InjuredLeg.right,
                    align: CrossAxisAlignment.end,
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              BalanceBar(leftPct: left, targetLeftPct: _targetLeft, tolerancePct: _tol),
              const SizedBox(height: 14),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: verdict.bg,
                  borderRadius: BorderRadius.circular(16),
                  border: verdict.bg == Colors.white ? Border.all(color: LiraColors.border) : null,
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(verdict.text,
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: verdict.fg)),
                  ),
                  if (verdict.sub.isNotEmpty)
                    Text(verdict.sub, style: TextStyle(fontSize: 12, color: verdict.fg)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),

          // ---- challenge ----
          if (_challengeOn)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
              child: Column(children: [
                ChallengeRing(
                  seconds: _challengeS,
                  total: _challengeTotal,
                  done: _challengeDone,
                  inZone: _lastInZone,
                ),
                const SizedBox(height: 12),
                Text(
                  _challengeDone
                      ? s.challengeDone
                      : !running
                          ? s.pressStart
                          : left == null
                              ? s.stepOnPlatform
                              : _lastInZone
                                  ? s.challengeKeepGoing
                                  : s.challengeBack,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark),
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _challengeS = 0;
                      _challengeDone = false;
                    }),
                    child: Text(s.restart),
                  ),
                  TextButton(onPressed: () => setState(() => _challengeOn = false), child: Text(s.cancel)),
                ]),
              ]),
            ),

          // ---- controls ----
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.sessionTime, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
                  Text(
                    _mmss(st.elapsed.inSeconds),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: LiraColors.greenDark),
                  ),
                ]),
                const Spacer(),
                FilledButton.icon(
                  onPressed: running
                      ? _stop
                      : (st.canStart ? _start : null),
                  icon: Icon(running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                  label: Text(running ? s.stop : s.start),
                  style: running
                      ? FilledButton.styleFrom(backgroundColor: LiraColors.green, foregroundColor: Colors.white)
                      : null,
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _challengeOn
                        ? null
                        : () => setState(() {
                              _challengeOn = true;
                              _challengeDone = false;
                              _challengeS = 0;
                            }),
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: Text(s.challenge30),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _estop,
                  icon: const Icon(Icons.pan_tool_rounded),
                  label: Text(s.emergencyStop),
                  style: FilledButton.styleFrom(
                    backgroundColor: LiraColors.danger,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(64, 48),
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 12),

          // ---- chart ----
          SectionCard(
            title: s.last30s,
            icon: Icons.show_chart_rounded,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              BalanceChart(
                history: _hist,
                capacity: _histCapacity,
                targetLeftPct: _targetLeft,
                tolerancePct: _tol,
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 14, children: [
                _Legend(color: LiraColors.left, text: s.leftFoot),
                _Legend(color: LiraColors.right, text: s.rightFoot),
                _Legend(color: LiraColors.sageLight, text: s.targetZone, thick: true),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _FootNumber extends StatelessWidget {
  const _FootNumber({
    required this.label,
    required this.value,
    required this.color,
    required this.injured,
    required this.align,
  });

  final String label;
  final double? value;
  final Color color;
  final bool injured;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(crossAxisAlignment: align, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        if (injured) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: LiraColors.danger, borderRadius: BorderRadius.circular(8)),
            child: Text(s.injuredTag,
                style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ]),
      Text(
        value == null ? '--' : '${value!.toStringAsFixed(1)}%',
        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: color, height: 1.15),
      ),
    ]);
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text, this.thick = false});

  final Color color;
  final String text;
  final bool thick;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 14,
          height: thick ? 8 : 3,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
      ]);
}
