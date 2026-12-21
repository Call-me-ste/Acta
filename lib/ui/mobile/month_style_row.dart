import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../shared/scelta_sheet.dart';
import '../shared/settings_icon.dart';

/// Preferenza per scegliere cosa mostrare nel Calendario Mese quando è compatto.
class MonthStyleRow extends StatelessWidget {
  const MonthStyleRow({super.key});

  @override
  Widget build(BuildContext context) {
    final stile = context.select<AppSettingsController, StileMeseCompatto>(
      (s) => s.stileMeseCompatto,
    );

    return ListTile(
      key: const ValueKey('impostazioni-stile-mese'),
      contentPadding: EdgeInsets.zero,
      leading: const SettingsIcon(
        Icons.calendar_view_month_outlined,
        SettingsIconTone.organizzazione,
      ),
      title: const Text('Vista mese compatta'),
      subtitle: Text(_etichetta(stile)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _scegli(context),
    );
  }

  static Future<void> _scegli(BuildContext context) async {
    final scelto = await mostraSceltaAzione(
      context,
      titolo: 'Vista mese compatta',
      voci: const [
        (
          valore: 'minimal',
          etichetta: 'Minimal (indicatori)',
          nota:
              'Barrette colore e badge To do nel mese compatto; titoli completi quando espandi le celle',
        ),
        (
          valore: 'anteprime',
          etichetta: 'Anteprime testo',
          nota: 'Mostra già i titoli su una riga anche nel mese compatto',
        ),
      ],
    );
    if (scelto == null || !context.mounted) return;
    final modo = scelto == StileMeseCompatto.anteprime.name
        ? StileMeseCompatto.anteprime
        : StileMeseCompatto.minimal;
    context.read<AppSettingsController>().setStileMeseCompatto(modo);
  }

  static String _etichetta(StileMeseCompatto stile) => switch (stile) {
        StileMeseCompatto.minimal => 'Minimal · indicatori',
        StileMeseCompatto.anteprime => 'Anteprime testo',
      };
}
