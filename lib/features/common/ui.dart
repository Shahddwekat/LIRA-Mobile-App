import 'package:flutter/material.dart';

import '../../data/models/patient.dart';

const kLeftColor = Color(0xFF2F6FDB);
const kRightColor = Color(0xFFD9822B);

String formatDate(DateTime? d) => d == null ? '—' : '${d.day}/${d.month}/${d.year}';

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
    ));
}

/// White rounded card with an optional title.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.trailing, required this.child});

  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(children: [
                Expanded(child: Text(title!, style: theme.textTheme.titleMedium)),
                if (trailing != null) trailing!,
              ]),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// "Label ........ value" row.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Text(label, style: TextStyle(color: muted)),
        const Spacer(),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Small coloured chip showing which leg is injured.
class InjuredLegChip extends StatelessWidget {
  const InjuredLegChip(this.leg, {super.key});

  final InjuredLeg leg;

  @override
  Widget build(BuildContext context) {
    final color = switch (leg) {
      InjuredLeg.left => kLeftColor,
      InjuredLeg.right => kRightColor,
      InjuredLeg.none => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(
        leg == InjuredLeg.none ? 'بدون إصابة محددة' : 'المصابة: ${leg.labelAr}',
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

/// Visual of the weight target: a bar split left/right with the allowed zone.
/// Always drawn left-to-right so the left foot is on the left, like the platform.
class TargetSplitBar extends StatelessWidget {
  const TargetSplitBar({super.key, required this.targetLeftPct, required this.tolerancePct});

  final int targetLeftPct;
  final int tolerancePct;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('L  $targetLeftPct%', style: const TextStyle(color: kLeftColor, fontWeight: FontWeight.w700, fontSize: 18)),
          const Spacer(),
          Text('${100 - targetLeftPct}%  R', style: const TextStyle(color: kRightColor, fontWeight: FontWeight.w700, fontSize: 18)),
        ]),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final zoneStart = w * ((targetLeftPct - tolerancePct).clamp(0, 100) / 100);
          final zoneWidth = w * ((2 * tolerancePct) / 100);
          return SizedBox(
            height: 18,
            child: Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Row(children: [
                  Expanded(flex: targetLeftPct, child: Container(color: kLeftColor)),
                  Expanded(flex: 100 - targetLeftPct, child: Container(color: kRightColor)),
                ]),
              ),
              Positioned(
                left: zoneStart,
                width: zoneWidth,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    border: Border.symmetric(vertical: BorderSide(color: Colors.white.withOpacity(0.9), width: 2)),
                  ),
                ),
              ),
            ]),
          );
        }),
        const SizedBox(height: 4),
        Center(
          child: Text('المسموح ±$tolerancePct%',
              textDirection: TextDirection.rtl, style: TextStyle(fontSize: 12, color: muted)),
        ),
      ]),
    );
  }
}

/// Full-screen centred message (loading, empty, error).
class CenterMessage extends StatelessWidget {
  const CenterMessage({super.key, required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: muted),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      ),
    );
  }
}
