import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../shared/scelta_sheet.dart';
import '../shared/settings_icon.dart';

/// Preferenza dedicata per i To do nei widget Android (4x4, 4x3, 4x2 e 2x2).
class WidgetTodoRow extends StatelessWidget {
  const WidgetTodoRow({super.key});

  static const List<(TodoInCalendario, String, String)> voci = [
    (
      TodoInCalendario.compatta,
      'Compatta',
      'Barra fissa in alto con il conteggio: si apre verso il basso; chiusa mostra solo gli eventi',
    ),
    (
      TodoInCalendario.nascosta,
      'Nascosta',
      'Solo eventi nei widget, nessun To do',
    ),
    (
      TodoInCalendario.pieni,
      'Pieni',
      'To do sempre in lista insieme agli eventi, con spunta diretta',
    ),
  ];

  static String titoloDi(TodoInCalendario modo) =>
      voci.firstWhere((voce) => voce.$1 == modo).$2;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsController>();

    return ListTile(
      key: const ValueKey('todo-nei-widget'),
      contentPadding: EdgeInsets.zero,
      leading: const SettingsIcon(
          Icons.widgets_outlined, SettingsIconTone.organizzazione),
      title: const Text('To do nei widget'),
      subtitle: Text(titoloDi(settings.todoNeiWidget)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _scegli(context, settings),
    );
  }

  Future<void> _scegli(
    BuildContext context,
    AppSettingsController settings,
  ) async {
    final scelto = await mostraSceltaAzione(
      context,
      titolo: 'To do nei widget',
      voci: [
        for (final (modo, titolo, spiegazione) in voci)
          (valore: modo.name, etichetta: titolo, nota: spiegazione),
      ],
    );
    if (scelto == null) return;

    for (final modo in TodoInCalendario.values) {
      if (modo.name == scelto) settings.setTodoNeiWidget(modo);
    }
  }
}
