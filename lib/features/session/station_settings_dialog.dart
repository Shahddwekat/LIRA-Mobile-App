import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';

/// Choose demo mode or the real ESP32 station, and its address.
Future<void> showStationSettings(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _StationSettingsDialog());

class _StationSettingsDialog extends ConsumerStatefulWidget {
  const _StationSettingsDialog();

  @override
  ConsumerState<_StationSettingsDialog> createState() => _StationSettingsDialogState();
}

class _StationSettingsDialogState extends ConsumerState<_StationSettingsDialog> {
  late bool _real;
  late final TextEditingController _host;

  @override
  void initState() {
    super.initState();
    final cur = ref.read(stationSettingsProvider);
    _real = cur.useRealStation;
    _host = TextEditingController(text: cur.host);
  }

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget option(bool value, String label, IconData icon) => RadioListTile<bool>(
          value: value,
          groupValue: _real,
          onChanged: (v) => setState(() => _real = v ?? false),
          title: Text(label),
          secondary: Icon(icon, color: LiraColors.green),
          contentPadding: EdgeInsets.zero,
        );
    return AlertDialog(
      title: Text(s.stationSettings),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          option(true, s.realStation, Icons.router_outlined),
          option(false, s.demoStation, Icons.science_outlined),
          if (_real) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _host,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: s.stationAddress, helperText: s.stationAddressHelp, helperMaxLines: 2),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () {
            final host = _host.text.trim().isEmpty ? 'lira.local' : _host.text.trim();
            ref.read(stationSettingsProvider.notifier).save(StationSettings(useRealStation: _real, host: host));
            Navigator.pop(context);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}
