import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models/patient.dart';

String formatDate(DateTime? d) => d == null ? '—' : '${d.day}/${d.month}/${d.year}';

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? LiraColors.danger : null,
    ));
}

/// Big dark-green rounded card (the "hero" of a screen).
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: LiraColors.green, borderRadius: BorderRadius.circular(28)),
        child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child),
      );
}

/// White rounded card with an optional title.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.icon, this.trailing, required this.child});

  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[
            Row(children: [
              if (icon != null) ...[
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(color: LiraColors.mint, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: LiraColors.green),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(title!,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: LiraColors.greenDark)),
              ),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 14),
          ],
          child,
        ]),
      );
}

/// "Label ........ value" row.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.ltrValue = false});

  final String label;
  final String value;

  /// Usernames, phone numbers... always read left-to-right.
  final bool ltrValue;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Text(label, style: const TextStyle(color: LiraColors.muted)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              textDirection: ltrValue ? TextDirection.ltr : null,
              style: const TextStyle(fontWeight: FontWeight.w600, color: LiraColors.greenDark),
            ),
          ),
        ]),
      );
}

/// Pill showing which leg is injured.
class InjuredLegChip extends StatelessWidget {
  const InjuredLegChip(this.leg, {super.key, this.onDark = false});

  final InjuredLeg leg;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final Color bg;
    final Color fg;
    if (onDark) {
      bg = Colors.white.withAlpha(36);
      fg = Colors.white;
    } else {
      bg = switch (leg) {
        InjuredLeg.left => LiraColors.left.withAlpha(30),
        InjuredLeg.right => LiraColors.right.withAlpha(40),
        InjuredLeg.none => LiraColors.mint,
      };
      fg = switch (leg) {
        InjuredLeg.left => LiraColors.left,
        InjuredLeg.right => const Color(0xFFB8613A),
        InjuredLeg.none => LiraColors.muted,
      };
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(s.injuredChip(leg), style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

/// Weight target: big L / R numbers and a split bar with the allowed zone.
/// Always left-to-right so the left foot is on the left, like the platform.
class TargetSplitBar extends StatelessWidget {
  const TargetSplitBar({
    super.key,
    required this.targetLeftPct,
    required this.tolerancePct,
    this.onDark = false,
  });

  final int targetLeftPct;
  final int tolerancePct;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = onDark ? LiraColors.leftOnDark : LiraColors.left;
    final right = onDark ? LiraColors.rightOnDark : LiraColors.right;
    final label = onDark ? Colors.white.withAlpha(190) : LiraColors.muted;

    Widget side(String code, String name, int pct, Color c, CrossAxisAlignment align) => Column(
          crossAxisAlignment: align,
          children: [
            Text('$pct%', style: TextStyle(color: c, fontSize: 30, fontWeight: FontWeight.w800, height: 1.1)),
            Text('$code · $name', style: TextStyle(color: label, fontSize: 12)),
          ],
        );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          side('L', s.leftFoot, targetLeftPct, left, CrossAxisAlignment.start),
          const Spacer(),
          side('R', s.rightFoot, 100 - targetLeftPct, right, CrossAxisAlignment.end),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final zoneStart = w * ((targetLeftPct - tolerancePct).clamp(0, 100) / 100);
          final zoneWidth = w * ((2 * tolerancePct) / 100);
          return SizedBox(
            height: 14,
            child: Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Row(children: [
                  Expanded(flex: targetLeftPct, child: Container(color: left)),
                  Expanded(flex: 100 - targetLeftPct, child: Container(color: right)),
                ]),
              ),
              Positioned(
                left: zoneStart,
                width: zoneWidth,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(70),
                    border: Border.symmetric(vertical: BorderSide(color: Colors.white.withAlpha(230), width: 2)),
                  ),
                ),
              ),
            ]),
          );
        }),
        const SizedBox(height: 6),
        Center(
          child: Text(
            s.allowed(tolerancePct),
            textDirection: s.ar ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(fontSize: 12, color: label),
          ),
        ),
      ]),
    );
  }
}

/// Number + label tile (used on hero cards and white cards).
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.onDark = false, this.icon});

  final String value;
  final String label;
  final bool onDark;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: onDark ? Colors.white.withAlpha(28) : Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: onDark ? LiraColors.peach : LiraColors.green),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: onDark ? Colors.white : LiraColors.greenDark,
                  )),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: onDark ? Colors.white.withAlpha(190) : LiraColors.muted)),
            ]),
          ),
        ]),
      );
}

/// Round avatar with the first letter of a name.
class NameAvatar extends StatelessWidget {
  const NameAvatar(this.name, {super.key, this.size = 46});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: LiraColors.sageLight, borderRadius: BorderRadius.circular(size / 3)),
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w700, color: LiraColors.green),
        ),
      );
}

/// Small "EN" / "ع" pill that switches the app language.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    return Tooltip(
      message: s.switchLanguage,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => ref.read(localeProvider.notifier).toggle(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: onDark ? Colors.white.withAlpha(36) : Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.translate, size: 16, color: onDark ? Colors.white : LiraColors.green),
            const SizedBox(width: 6),
            Text(s.otherLanguageCode,
                style: TextStyle(fontWeight: FontWeight.w700, color: onDark ? Colors.white : LiraColors.green)),
          ]),
        ),
      ),
    );
  }
}

/// The "⋮" account menu: language, change password, sign out.
class AccountMenu extends ConsumerWidget {
  const AccountMenu({
    super.key,
    required this.onChangePassword,
    required this.onSignOut,
    this.onDark = false,
    this.onStationSettings,
  });

  final VoidCallback onChangePassword;
  final VoidCallback onSignOut;
  final bool onDark;

  /// Therapist only: choose demo mode or the real station.
  final VoidCallback? onStationSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert, color: onDark ? Colors.white : LiraColors.greenDark),
      onSelected: (v) {
        if (v == 'lang') ref.read(localeProvider.notifier).toggle();
        if (v == 'password') onChangePassword();
        if (v == 'logout') onSignOut();
        if (v == 'station') onStationSettings?.call();
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'lang', child: ListTile(leading: const Icon(Icons.translate), title: Text(s.switchLanguage))),
        if (onStationSettings != null)
          PopupMenuItem(value: 'station', child: ListTile(leading: const Icon(Icons.router_outlined), title: Text(s.stationSettings))),
        PopupMenuItem(value: 'password', child: ListTile(leading: const Icon(Icons.lock_outline), title: Text(s.changePassword))),
        PopupMenuItem(value: 'logout', child: ListTile(leading: const Icon(Icons.logout), title: Text(s.signOut))),
      ],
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
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(icon, size: 36, color: LiraColors.sage),
            ),
            const SizedBox(height: 14),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: LiraColors.muted, height: 1.5)),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}
