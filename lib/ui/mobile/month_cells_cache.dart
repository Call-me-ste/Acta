import 'package:flutter/material.dart';

import '../../features/calendar/month_grid_geometry.dart';
import '../../features/events/domain/event_occurrence.dart';
import '../../features/palette/domain/palette.dart';
import '../shared/event_colors.dart';
import 'month_cache.dart';
import 'month_grid_cells.dart';
import 'month_grid_painter.dart';

/// Conserva i paragrafi dei giorni che mantengono lo stesso contenuto.
class CelleDeiMesi {
  final _mesi = CachePerMese<_CelleMese>();

  List<GiornoPronto> di({
    required DateTime mese,
    required DateTime oggi,
    required Map<DateTime, List<EventOccurrence>> eventi,
    required Map<DateTime, int> conteggi,
    required StiliDelMese stili,
    required ColorScheme scheme,
    required Palette palette,
    required double larghezzaNumero,
    int primoGiornoSettimana = DateTime.monday,
  }) {
    final cache = _mesi.di(
      mese: mese,
      firma: (
        oggi,
        stili.numero,
        stili.oltre,
        stili.badge,
        scheme,
        palette,
        larghezzaNumero,
        primoGiornoSettimana,
      ),
      prepara: _CelleMese.new,
    );
    if (identical(cache.eventi, eventi) &&
        identical(cache.conteggi, conteggi)) {
      return cache.celle;
    }

    final geometria = MonthGridGeometry(
      month: mese,
      primoGiornoSettimana: primoGiornoSettimana,
    );
    GiornoPronto cella(int indice) {
      final giorno = geometria.giornoA(indice);
      if (cache.celle.isNotEmpty &&
          identical(cache.eventi?[giorno], eventi[giorno]) &&
          cache.conteggi?[giorno] == conteggi[giorno]) {
        return cache.celle[indice];
      }
      return preparaGiorno(
        indice: indice,
        giorno: giorno,
        mese: mese,
        oggi: oggi,
        stili: stili,
        scheme: scheme,
        eventsByDay: eventi,
        todoCounts: conteggi,
        coloreEvento: (evento) =>
            occurrenceColorFor(palette, scheme.brightness, evento),
        larghezzaNumero: larghezzaNumero,
      );
    }

    final celle = List.generate(geometria.giorni, cella, growable: false);
    cache
      ..eventi = eventi
      ..conteggi = conteggi
      ..celle = celle;
    return celle;
  }
}

class _CelleMese {
  Map<DateTime, List<EventOccurrence>>? eventi;
  Map<DateTime, int>? conteggi;
  List<GiornoPronto> celle = const [];
}
