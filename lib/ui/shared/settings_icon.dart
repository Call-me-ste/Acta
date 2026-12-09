import 'package:flutter/material.dart';

import '../../theme/design_tokens.dart';

enum SettingsIconTone {
  aspetto(Color(0xffd7e3ff), Color(0xff284777)),
  organizzazione(Color(0xffeddcff), Color(0xff523c73)),
  avvisi(Color(0xffffdbc8), Color(0xff6e3810)),
  dati(Color(0xff9ef2e4), Color(0xff005048)),
  app(Color(0xffd3e4ff), Color(0xff1d4875));

  const SettingsIconTone(this._chiaro, this._scuro);

  final Color _chiaro;
  final Color _scuro;
}

class SettingsIcon extends StatelessWidget {
  const SettingsIcon(this.icon, this.tone, {super.key});

  final IconData icon;
  final SettingsIconTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scuro = theme.brightness == Brightness.dark;
    final superficie = scuro ? tone._scuro : tone._chiaro;
    final simbolo = scuro ? tone._chiaro : tone._scuro;
    final background = Color.alphaBlend(
      superficie.withValues(alpha: .64),
      theme.colorScheme.surface,
    );
    return ExcludeSemantics(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Icon(icon, size: 20, color: simbolo),
      ),
    );
  }
}
