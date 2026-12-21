import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/events/event_provider.dart';
import '../../features/filters/filtro_condiviso.dart';
import '../../features/palette/palette_controller.dart';
import '../../features/settings/app_settings_controller.dart';
import '../../features/todos/todo_provider.dart';
import 'month_cells_cache.dart';
import 'month_grid_cells.dart';
import 'month_window_cache.dart';

/// Prepara un mese alla volta dopo il disegno, in assenza di animazioni.
class PrecaricoDeiMesi {
  PrecaricoDeiMesi({required this.scalda, required this.inMovimento});

  final void Function(DateTime mese) scalda;
  final bool Function() inMovimento;
  Object? _firma;
  int _richiesta = 0;
  bool _completo = false;

  void programma(DateTime centro, Object firma) {
    final mese = DateTime(centro.year, centro.month);
    final chiave = (mese, firma);
    if (_firma == chiave) return;
    _firma = chiave;
    _completo = false;
    final richiesta = ++_richiesta;
    final mesi = [1, -1];
    final binding = WidgetsBinding.instance;

    void prossimo() {
      binding.addPostFrameCallback((_) {
        if (richiesta != _richiesta) return;
        if (binding.transientCallbackCount > 0 || inMovimento()) {
          prossimo();
          return;
        }
        scalda(DateTime(mese.year, mese.month + mesi.removeAt(0)));
        if (mesi.isEmpty) {
          _completo = true;
          return;
        }
        prossimo();
        binding.ensureVisualUpdate();
      });
    }

    prossimo();
  }

  void sospendi() {
    if (_completo) return;
    _firma = null;
    _richiesta++;
  }
}

/// Prepara le finestre dati e i numeri del mese fuori dal gesto.
void scaldaIlMese(
  BuildContext context, {
  required DateTime mese,
  required FinestreDeiMesi finestre,
  required CelleDeiMesi celle,
  required FiltroCondiviso filtro,
}) {
  final eventi = context.read<EventProvider>();
  final todo = context.read<TodoProvider>();

  final theme = Theme.of(context);
  final stili = StiliDelMese.di(theme, theme.colorScheme);
  // Con la modalita' Â«nascostaÂ» il precaricamento prepara celle **senza pallini**:
  // prepararle con i pallini sarebbe lavoro per un disegno che non si fa, e la
  // firma diversa farebbe ricalcolare tutto al primo cambio di modalita'.
  final settings = context.read<AppSettingsController>();
  final conTodo = settings.todoInCalendario != TodoInCalendario.nascosta;
  final palette =
      context.read<PaletteController>().resolve(settings.activePaletteId);
  final finestra = finestre.di(
    mese: mese,
    eventi: eventi,
    todo: todo,
    filtro: filtro,
  );

  final adesso = DateTime.now();
  celle.di(
    mese: mese,
    oggi: DateTime(adesso.year, adesso.month, adesso.day),
    eventi: finestra.eventsByDay,
    conteggi: conTodo ? finestra.todoCounts : const {},
    stili: stili,
    scheme: theme.colorScheme,
    palette: palette,
    larghezzaNumero: MisureMese.di(
      context,
      cellWidth: MediaQuery.sizeOf(context).width / 7,
    ).latoNumero,
    primoGiornoSettimana: settings.primoGiornoSettimana,
  );
}
