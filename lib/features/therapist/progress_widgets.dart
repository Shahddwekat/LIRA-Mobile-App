import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase_providers.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models/progress_entry.dart';
import '../common/ui.dart';

// ===========================================================================
// Add / edit one progress check (bottom sheet)
// ===========================================================================

Future<void> showProgressSheet(BuildContext context, {required String patientId, ProgressEntry? existing, int? lastPhase}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LiraColors.mint,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ProgressSheet(patientId: patientId, existing: existing, lastPhase: lastPhase),
    );

class _ProgressSheet extends ConsumerStatefulWidget {
  const _ProgressSheet({required this.patientId, this.existing, this.lastPhase});

  final String patientId;
  final ProgressEntry? existing;
  final int? lastPhase;

  @override
  ConsumerState<_ProgressSheet> createState() => _ProgressSheetState();
}

class _ProgressSheetState extends ConsumerState<_ProgressSheet> {
  late DateTime _date;
  late int _flexion;
  late int _extension;
  late int _pain;
  late int _swelling;
  late int _phase;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    _flexion = e?.flexion ?? 90;
    _extension = e?.extensionLag ?? 0;
    _pain = e?.pain ?? 2;
    _swelling = e?.swelling ?? 0;
    _phase = e?.phase ?? widget.lastPhase ?? 1;
  }

  Future<void> _save() async {
    final s = S.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(patientRepositoryProvider).saveProgress(
            widget.patientId,
            ProgressEntry(
              id: widget.existing?.id ?? '',
              date: _date,
              flexion: _flexion,
              extensionLag: _extension,
              pain: _pain,
              swelling: _swelling,
              phase: _phase,
            ),
          );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, s.checkSaved);
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteCheckQ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: LiraColors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 44),
            ),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(patientRepositoryProvider).deleteProgress(widget.patientId, widget.existing!.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, s.error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(widget.existing == null ? s.addCheck : s.editCheck,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
              ),
              if (widget.existing != null)
                IconButton(
                  tooltip: s.deleteCheck,
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline, color: LiraColors.danger),
                ),
            ]),
            const SizedBox(height: 10),

            // date
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                leading: const Icon(Icons.event_outlined, color: LiraColors.green),
                title: Text(s.checkDate, style: const TextStyle(color: LiraColors.muted, fontSize: 13)),
                subtitle: Text(formatDate(_date),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(now.year - 5),
                    lastDate: now,
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            const SizedBox(height: 10),

            // knee range of motion
            _SliderCard(
              icon: Icons.straighten_rounded,
              title: s.flexion,
              hint: s.flexionHint,
              value: _flexion,
              unit: '°',
              min: 0,
              max: 150,
              divisions: 30,
              onChanged: (v) => setState(() => _flexion = v),
            ),
            _SliderCard(
              icon: Icons.horizontal_rule_rounded,
              title: s.extensionLag,
              hint: s.extensionLagHint,
              value: _extension,
              unit: '°',
              min: 0,
              max: 30,
              divisions: 30,
              onChanged: (v) => setState(() => _extension = v),
            ),

            // pain
            _SliderCard(
              icon: Icons.sentiment_dissatisfied_outlined,
              title: s.pain,
              hint: '0 – 10',
              value: _pain,
              unit: '/10',
              min: 0,
              max: 10,
              divisions: 10,
              color: _painColor(_pain),
              onChanged: (v) => setState(() => _pain = v),
            ),

            // swelling
            _Card(
              icon: Icons.water_drop_outlined,
              title: s.swelling,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [for (var i = 0; i <= 3; i++) ButtonSegment(value: i, label: Text(s.swellingLevel(i)))],
                selected: {_swelling},
                onSelectionChanged: (v) => setState(() => _swelling = v.first),
              ),
            ),

            // phase
            _Card(
              icon: Icons.flag_outlined,
              title: s.rehabPhase,
              child: Column(children: [
                for (final p in [1, 2, 3, 4, 5])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: _phase == p ? LiraColors.green : LiraColors.mint,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _phase = p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(children: [
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _phase == p ? LiraColors.peach : Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Text('$p',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
                            ),
                            const SizedBox(width: 10),
                            Text(s.phaseName(p),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _phase == p ? Colors.white : LiraColors.greenDark,
                                )),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: LiraColors.onPeach),
                    )
                  : Text(s.save),
            ),
          ]),
        ),
      ),
    );
  }
}

Color _painColor(int p) => p <= 3
    ? const Color(0xFF1E7A4E)
    : p <= 6
        ? const Color(0xFFB8613A)
        : LiraColors.danger;

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.title, required this.child, this.trailing});

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: LiraColors.green),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
            ),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 8),
          child,
        ]),
      );
}

class _SliderCard extends StatelessWidget {
  const _SliderCard({
    required this.icon,
    required this.title,
    required this.hint,
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.color = LiraColors.greenDark,
  });

  final IconData icon;
  final String title;
  final String hint;
  final int value;
  final String unit;
  final int min;
  final int max;
  final int divisions;
  final Color color;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => _Card(
        icon: icon,
        title: title,
        trailing: Text('$value$unit',
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Slider(
                value: value.toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: divisions,
                onChanged: (v) => onChanged(v.round()),
              ),
            ),
            IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ]),
          Text(hint, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        ]),
      );
}

// ===========================================================================
// Progress tab content: latest values, charts, history
// ===========================================================================

class ProgressView extends ConsumerWidget {
  const ProgressView({super.key, required this.patientId, this.editable = true, this.lastPhase});

  final String patientId;

  /// Therapist = true (can add/edit). Patient = false (read only).
  final bool editable;
  final int? lastPhase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final async = ref.watch(patientProgressProvider(patientId));
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => CenterMessage(icon: Icons.error_outline, text: s.error(e)),
      data: (list) {
        if (list.isEmpty) {
          return CenterMessage(
            icon: Icons.insights_outlined,
            text: s.noProgressYet,
            action: editable
                ? FilledButton.icon(
                    onPressed: () => showProgressSheet(context, patientId: patientId, lastPhase: lastPhase),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(s.addCheck),
                  )
                : null,
          );
        }
        final last = list.last;
        final prev = list.length > 1 ? list[list.length - 2] : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // ---- latest values ----
          SectionCard(
            title: '${s.latest} · ${formatDate(last.date)}',
            icon: Icons.assignment_turned_in_outlined,
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: _Metric(
                    label: s.flexion,
                    value: last.flexion == null ? '—' : '${last.flexion}°',
                    delta: _delta(last.flexion, prev?.flexion, higherIsBetter: true, unit: '°'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Metric(
                    label: s.extensionLag,
                    value: last.extensionLag == null ? '—' : '${last.extensionLag}°',
                    delta: _delta(last.extensionLag, prev?.extensionLag, higherIsBetter: false, unit: '°'),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _Metric(
                    label: s.pain,
                    value: last.pain == null ? '—' : '${last.pain}/10',
                    valueColor: last.pain == null ? null : _painColor(last.pain!),
                    delta: _delta(last.pain, prev?.pain, higherIsBetter: false, unit: ''),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _Metric(label: s.swelling, value: s.swellingLevel(last.swelling))),
              ]),
              const SizedBox(height: 10),
              PhaseBar(phase: last.phase),
            ]),
          ),

          // ---- charts ----
          if (list.length >= 2) ...[
            SectionCard(
              title: s.flexionOverTime,
              icon: Icons.show_chart_rounded,
              child: _LineChart(
                points: [for (final e in list) if (e.flexion != null) (e.date, e.flexion!.toDouble())],
                minY: 0,
                maxY: 150,
                color: LiraColors.green,
                unit: '°',
              ),
            ),
            SectionCard(
              title: s.painOverTime,
              icon: Icons.show_chart_rounded,
              child: _LineChart(
                points: [for (final e in list) if (e.pain != null) (e.date, e.pain!.toDouble())],
                minY: 0,
                maxY: 10,
                color: LiraColors.peachDark,
                unit: '',
              ),
            ),
          ],

          // ---- history ----
          SectionCard(
            title: s.history,
            icon: Icons.history_rounded,
            child: Column(children: [
              for (final e in list.reversed)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: LiraColors.mint,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: editable ? () => showProgressSheet(context, patientId: patientId, existing: e) : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: Text(e.phase?.toString() ?? '–',
                                style: const TextStyle(fontWeight: FontWeight.w800, color: LiraColors.green)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(formatDate(e.date),
                                  style: const TextStyle(fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
                              Text(
                                [
                                  if (e.flexion != null) '${s.flexion} ${e.flexion}°',
                                  if (e.pain != null) '${s.pain} ${e.pain}/10',
                                  if (e.swelling != null) '${s.swelling}: ${s.swellingLevel(e.swelling)}',
                                ].join(' · '),
                                style: const TextStyle(fontSize: 12, color: LiraColors.muted),
                              ),
                            ]),
                          ),
                          if (editable) const Icon(Icons.edit_outlined, size: 18, color: LiraColors.sage),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]);
      },
    );
  }

  /// "+10°" in green when it got better, red when worse.
  static (String, bool)? _delta(int? now, int? before, {required bool higherIsBetter, required String unit}) {
    if (now == null || before == null || now == before) return null;
    final d = now - before;
    final better = higherIsBetter ? d > 0 : d < 0;
    return ('${d > 0 ? '+' : ''}$d$unit', better);
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.delta, this.valueColor});

  final String label;
  final String value;
  final (String, bool)? delta;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        Text(value,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: valueColor ?? LiraColors.greenDark)),
        if (delta != null)
          Text(
            s.sinceLast('\u200E${delta!.$1}'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: delta!.$2 ? const Color(0xFF1E7A4E) : LiraColors.danger,
            ),
          ),
      ]),
    );
  }
}

/// Five segments, the current phase filled, with its name.
class PhaseBar extends StatelessWidget {
  const PhaseBar({super.key, required this.phase, this.onDark = false});

  final int? phase;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = phase ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text(s.rehabPhase,
            style: TextStyle(fontSize: 12, color: onDark ? Colors.white.withAlpha(190) : LiraColors.muted)),
        const Spacer(),
        Text(phase == null ? s.phaseName(null) : '${s.phaseShort(p)} · ${s.phaseName(p)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: onDark ? Colors.white : LiraColors.greenDark,
            )),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (var i = 1; i <= 5; i++) ...[
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: i <= p
                    ? (onDark ? LiraColors.peach : LiraColors.green)
                    : (onDark ? Colors.white.withAlpha(40) : LiraColors.sageLight),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          if (i < 5) const SizedBox(width: 4),
        ],
      ]),
    ]);
  }
}

/// Simple line chart over dates.
class _LineChart extends StatelessWidget {
  const _LineChart({
    required this.points,
    required this.minY,
    required this.maxY,
    required this.color,
    required this.unit,
  });

  final List<(DateTime, double)> points;
  final double minY;
  final double maxY;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr, // time flows left to right
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 140,
            child: CustomPaint(painter: _LinePainter(points, minY, maxY, color, unit)),
          ),
          if (points.length >= 2)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Text(formatDate(points.first.$1), style: const TextStyle(fontSize: 11, color: LiraColors.muted)),
                const Spacer(),
                Text(formatDate(points.last.$1), style: const TextStyle(fontSize: 11, color: LiraColors.muted)),
              ]),
            ),
        ]),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.minY, this.maxY, this.color, this.unit);

  final List<(DateTime, double)> points;
  final double minY;
  final double maxY;
  final Color color;
  final String unit;

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 18.0, padSide = 14.0;
    final w = size.width - 2 * padSide, h = size.height - padTop - 4;

    // light grid
    final grid = Paint()
      ..color = LiraColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = padTop + h * i / 3;
      canvas.drawLine(Offset(padSide, y), Offset(size.width - padSide, y), grid);
    }
    if (points.isEmpty) return;

    final t0 = points.first.$1.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.$1.millisecondsSinceEpoch.toDouble();
    final span = math.max(1.0, t1 - t0);
    Offset at((DateTime, double) p) => Offset(
          padSide + (points.length == 1 ? w / 2 : w * (p.$1.millisecondsSinceEpoch - t0) / span),
          padTop + h * (1 - ((p.$2 - minY) / (maxY - minY)).clamp(0.0, 1.0)),
        );

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = at(points[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color,
    );

    for (var i = 0; i < points.length; i++) {
      final o = at(points[i]);
      canvas.drawCircle(o, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
          o,
          5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = color);
      // value label above the point
      final tp = TextPainter(
        text: TextSpan(
          text: '${points[i].$2.round()}$unit',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy - tp.height - 6));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}
