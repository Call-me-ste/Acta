import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../shared/scelta_sheet.dart';
import '../shared/settings_icon.dart';

/// Preferenza per scegliere il primo giorno della settimana (Lunedì o Domenica).
class WeekStartRow extends StatelessWidget {
  const WeekStartRow({super.key});

  @override
  Widget build(BuildContext context) {
    final inizio = context.select<AppSettingsController, InizioSettimana>(
      (s) => s.inizioSettimana,
    );

    return ListTile(
      key: const ValueKey('impostazioni-inizio-settimana'),
      contentPadding: EdgeInsets.zero,
      leading: const SettingsIcon(
        Icons.today_outlined,
        SettingsIconTone.organizzazione,
      ),
      title: const Text('Primo giorno della settimana'),
      subtitle: Text(inizio == InizioSettimana.domenica ? 'Domenica' : 'Lunedì'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _scegli(context),
    );
  }

  static Future<void> _scegli(BuildContext context) async {
    final scelto = await mostraSceltaAzione(
      context,
      titolo: 'Primo giorno della settimana',
      voci: const [
        (
          valore: 'lunedi',
          etichetta: 'Lunedì',
          nota: 'Settimana da lunedì a domenica',
        ),
        (
          valore: 'domenica',
          etichetta: 'Domenica',
          nota: 'Settimana da domenica a sabato',
        ),
      ],
    );
    if (scelto == null || !context.mounted) return;
    final valore = scelto == InizioSettimana.domenica.name
        ? InizioSettimana.domenica
        : InizioSettimana.lunedi;
    context.read<AppSettingsController>().setInizioSettimana(valore);
  }
}
