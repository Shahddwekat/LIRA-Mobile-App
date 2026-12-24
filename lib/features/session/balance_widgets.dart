import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';

// ===========================================================================
// Platform seen from above, with both feet coloured by how much weight is on them
// ===========================================================================

class PlatformView extends StatelessWidget {
  const PlatformView({
    super.key,
    required this.leftPct,
    required this.active,
    this.emptyText,
  });

  /// Left foot share (0–100). Right = 100 - left.
  final double leftPct;

  /// false = grey feet (no live data / nobody on the platform).
  final bool active;

  /// Shown in the middle when nobody is standing on it.
  final String? emptyText;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(children: [
          Positioned.fill(
            child: CustomPaint(painter: _PlatformPainter(leftPct: leftPct, active: active)),
          ),
          if (emptyText != null)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(14)),
                child: Text(emptyText!,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: LiraColors.muted)),
              ),
            ),
        ]),
      );
}

class _PlatformPainter extends CustomPainter {
  _PlatformPainter({required this.leftPct, required this.active});

  final double leftPct;
  final bool active;

  static Path? _foot;

  /// One foot (right foot, toes up) in a 60 x 140 box.
  static Path get foot => _foot ??= () {
        final p = Path()
          ..moveTo(30, 138)
          ..cubicTo(16, 138, 12, 126, 13, 110)
          ..cubicTo(14, 96, 21, 84, 21, 68)
          ..cubicTo(21, 52, 12, 42, 13, 28)
          ..cubicTo(14, 14, 28, 10, 40, 13)
          ..cubicTo(52, 16, 55, 30, 53, 48)
          ..cubicTo(51, 66, 47, 82, 47, 100)
          ..cubicTo(47, 118, 46, 138, 30, 138)
          ..close();
        const toes = <List<double>>[
          [17, 7, 7],
          [29, 3, 5],
          [38, 5, 4.5],
          [46, 9, 4],
          [52, 15, 3.5],
        ];
        for (final t in toes) {
          p.addOval(Rect.fromCircle(center: Offset(t[0], t[1]), radius: t[2]));
        }
        return p;
      }();

  Color _footColor(Color base, double pct) {
    if (!active) return const Color(0x59968F86);
    // 15% load = very light, 85% = full colour.
    final k = ((pct - 15) / 70).clamp(0.0, 1.0);
    return base.withAlpha((255 * (0.15 + 0.8 * k)).round());
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Drawing is designed on a 400 x 300 grid, then scaled.
    final s = size.width / 400;
    canvas.save();
    canvas.scale(s, s);

    final frame = RRect.fromRectAndRadius(const Rect.fromLTWH(6, 6, 388, 288), const Radius.circular(16));
    canvas.drawRRect(frame, Paint()..color = const Color(0xFFE6D7BD));
    canvas.drawRRect(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFC9B48C));
    final plate = Paint()..color = const Color(0xFFF8F3EA);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(20, 20, 174, 260), const Radius.circular(10)), plate);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(206, 20, 174, 260), const Radius.circular(10)), plate);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(197, 20, 6, 260), const Radius.circular(3)),
        Paint()..color = const Color(0xFFC9B48C));

    void drawFoot({required bool left, required double pct, required Color base}) {
      canvas.save();
      if (left) {
        canvas.translate(149, 52);
        canvas.scale(-1.4, 1.4); // mirror: big toe on the inside
      } else {
        canvas.translate(251, 52);
        canvas.scale(1.4, 1.4);
      }
      canvas.drawPath(foot, Paint()..color = _footColor(base, pct));
      canvas.drawPath(
          foot,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = active ? base : const Color(0x99968F86));
      canvas.restore();
    }

    drawFoot(left: true, pct: leftPct, base: LiraColors.left);
    drawFoot(left: false, pct: 100 - leftPct, base: LiraColors.right);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlatformPainter old) => old.leftPct != leftPct || old.active != active;
}

// ===========================================================================
// Live split bar with the patient's target zone
// ===========================================================================

class BalanceBar extends StatelessWidget {
  const BalanceBar({
    super.key,
    required this.leftPct,
    required this.targetLeftPct,
    required this.tolerancePct,
  });

  /// null = no live data (bar shows 50/50 in grey).
  final double? leftPct;
  final int targetLeftPct;
  final int tolerancePct;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final l = leftPct ?? 50;
    final on = leftPct != null;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 22,
            child: Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: w * l / 100,
                    color: on ? LiraColors.left : LiraColors.sageLight,
                  ),
                  Expanded(child: Container(color: on ? LiraColors.right : LiraColors.mint)),
                ]),
              ),
              // target zone
              Positioned(
                left: w * ((targetLeftPct - tolerancePct).clamp(0, 100) / 100),
                width: w * (2 * tolerancePct / 100),
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    border: Border.symmetric(vertical: BorderSide(color: Colors.white.withAlpha(240), width: 2)),
                  ),
                ),
              ),
              // target line
              Positioned(
                left: w * targetLeftPct / 100 - 1,
                width: 2,
                top: 0,
                bottom: 0,
                child: Container(color: LiraColors.greenDark),
              ),
            ]),
          );
        }),
        const SizedBox(height: 6),
        Row(children: [
          const Text('L', style: TextStyle(fontSize: 12, color: LiraColors.muted)),
          const Spacer(),
          Text('${s.targetZone} $targetLeftPct / ${100 - targetLeftPct}',
              textDirection: s.ar ? TextDirection.rtl : TextDirection.ltr,
              style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
          const Spacer(),
          const Text('R', style: TextStyle(fontSize: 12, color: LiraColors.muted)),
        ]),
      ]),
    );
  }
}

// ===========================================================================
// Last 30 seconds chart (left % and right %, with the target bands)
// ===========================================================================

class BalanceChart extends StatelessWidget {
  const BalanceChart({
    super.key,
    required this.history,
    required this.capacity,
    required this.targetLeftPct,
    required this.tolerancePct,
  });

  final List<double> history;
  final int capacity;
  final int targetLeftPct;
  final int tolerancePct;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 150,
        width: double.infinity,
        child: Directionality(
          textDirection: TextDirection.ltr, // time always flows left to right
          child: CustomPaint(
            painter: _ChartPainter(
              history: List.of(history),
              capacity: capacity,
              targetLeftPct: targetLeftPct,
              tolerancePct: tolerancePct,
            ),
          ),
        ),
      );
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.history,
    required this.capacity,
    required this.targetLeftPct,
    required this.tolerancePct,
  });

  final List<double> history;
  final int capacity;
  final int targetLeftPct;
  final int tolerancePct;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double y(double p) => h - ((p.clamp(10, 90) - 10) / 80) * h; // shows 10%..90%

    void band(int centre, Color c) {
      final top = y((centre + tolerancePct).toDouble());
      final bottom = y((centre - tolerancePct).toDouble());
      canvas.drawRect(Rect.fromLTRB(0, top, w, bottom), Paint()..color = c);
    }

    if (targetLeftPct == 50) {
      band(50, LiraColors.green.withAlpha(30));
    } else {
      band(targetLeftPct, LiraColors.left.withAlpha(30));
      band(100 - targetLeftPct, LiraColors.right.withAlpha(36));
    }

    // dashed 50% line
    final dash = Paint()
      ..color = LiraColors.border
      ..strokeWidth = 1;
    for (double x = 0; x < w; x += 8) {
      canvas.drawLine(Offset(x, y(50)), Offset(math.min(x + 4, w), y(50)), dash);
    }

    if (history.length < 2) return;
    final step = w / (capacity - 1);
    Path line(double Function(double) f) {
      final p = Path();
      for (var i = 0; i < history.length; i++) {
        final px = w - (history.length - 1 - i) * step;
        final py = y(f(history[i]));
        i == 0 ? p.moveTo(px, py) : p.lineTo(px, py);
      }
      return p;
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line((v) => v), stroke..color = LiraColors.left);
    canvas.drawPath(line((v) => 100 - v), stroke..color = LiraColors.right);
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

// ===========================================================================
// 30-second challenge ring
// ===========================================================================

class ChallengeRing extends StatelessWidget {
  const ChallengeRing({
    super.key,
    required this.seconds,
    required this.total,
    required this.done,
    required this.inZone,
  });

  final double seconds;
  final double total;
  final bool done;
  final bool inZone;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = math.max(0, (total - seconds).ceil());
    return SizedBox(
      width: 160,
      height: 160,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: (seconds / total).clamp(0.0, 1.0),
            strokeWidth: 14,
            strokeCap: StrokeCap.round,
            backgroundColor: LiraColors.mint,
            color: done || inZone ? LiraColors.green : LiraColors.peachDark,
          ),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          if (done)
            const Icon(Icons.emoji_events_rounded, size: 44, color: LiraColors.peachDark)
          else
            Text('$left', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: LiraColors.greenDark)),
          if (!done) Text(s.secondsLeft, style: const TextStyle(fontSize: 12, color: LiraColors.muted)),
        ]),
      ]),
    );
  }
}
