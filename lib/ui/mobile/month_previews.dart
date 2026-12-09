import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../features/categories/category_controller.dart';
import '../../features/calendar/month_grid_geometry.dart';
import '../../features/events/domain/event_occurrence.dart';
import '../../features/todos/domain/todo.dart';
import '../../theme/color_resolver.dart';
import '../shared/event_colors.dart';

part 'month_preview_row.dart';

class AnteprimeMese extends ChangeNotifier {
  Object? _firma;
  Object? _stile;
  Map<DateTime, List<EventOccurrence>> _eventi = const {};
  Map<DateTime, List<Todo>> _todo = const {};
  Map<DateTime, int> _conteggi = const {};
  Map<int, AnteprimeGiorno> _giorni = const {};
  Iterator<MapEntry<int, AnteprimeGiorno>>? _lavoro;
  int? _callback;

  Map<int, AnteprimeGiorno> prepara(
    BuildContext context, {
    required bool attiva,
    required MonthGridGeometry geometria,
    required Map<DateTime, List<EventOccurrence>> eventi,
    required Map<DateTime, List<Todo>> todo,
    required Map<DateTime, int> conteggi,
    required double spazio,
  }) {
    final theme = Theme.of(context);
    final palette = activePalette(context);
    final categorie = context.watch<CategoryController?>();
    final scaler = MediaQuery.textScalerOf(context);
    final stile = (
      geometria.mese,
      geometria.cellWidth,
      spazio,
      theme,
      palette,
      categorie?.all,
      scaler,
    );
    final firma = (stile, eventi, todo, conteggi);
    if (_firma == firma) {
      _programma(attiva);
      return _giorni;
    }
    _annulla();
    if (_stile != stile) {
      _libera();
      _giorni = {};
    } else {
      _giorni.removeWhere((indice, pronto) {
        final giorno = geometria.giornoA(indice);
        final cambia = !listEquals(_eventi[giorno], eventi[giorno]) ||
            !listEquals(_todo[giorno], todo[giorno]) ||
            _conteggi[giorno] != conteggi[giorno];
        if (cambia) pronto.dispose();
        return cambia;
      });
    }
    _firma = firma;
    _stile = stile;
    _eventi = eventi;
    _todo = todo;
    _conteggi = conteggi;
    _lavoro = null;
    if (eventi.isEmpty && conteggi.isEmpty) return _giorni;
    final testo = theme.textTheme.labelSmall!.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: FontWeight.w500,
      height: 1.15,
      letterSpacing: 0,
    );
    final larghezza = geometria.cellWidth - 2 * bordoAnteprima;
    final tenue = theme.colorScheme.onSurfaceVariant;
    Color coloreEvento(EventOccurrence evento) =>
        occurrenceColorFor(palette, theme.brightness, evento);
    Color coloreTodo(Todo attivita) {
      for (final id in attivita.categoryIds) {
        final colore =
            storedElementColorFor(palette, categorie?.byId(id)?.colorHex);
        if (colore != null && colore.a > 0) return colore;
      }
      final indice = attivita.colorIndex;
      return indice == null
          ? tenue
          : ColorResolver.elementColor(
              palette: palette, brightness: theme.brightness, index: indice);
    }

    _lavoro = _preparaGiorni(
      geometria,
      eventi,
      todo,
      conteggi,
      spazio,
      testo,
      larghezza,
      scaler,
      tenue,
      categorie,
      coloreEvento,
      coloreTodo,
    ).iterator;
    _programma(attiva);
    return _giorni;
  }

  void _programma(bool attiva) {
    if (!attiva) {
      _annulla();
      return;
    }
    if (_callback != null || _lavoro == null) return;
    _callback = SchedulerBinding.instance.scheduleFrameCallback((_) {
      _callback = null;
      final lavoro = _lavoro!;
      final tempo = Stopwatch()..start();
      var aggiornato = false;
      // I paragrafi costano soprattutto alla prima espansione. Si preparano
      // in piccoli lotti, anche col mese già aperto in modalità compatta.
      while (tempo.elapsedMicroseconds < 1400) {
        if (!lavoro.moveNext()) {
          _lavoro = null;
          break;
        }
        final giorno = lavoro.current;
        _giorni[giorno.key] = giorno.value;
        aggiornato = true;
      }
      if (aggiornato) notifyListeners();
      _programma(true);
    });
  }

  void _annulla() {
    final id = _callback;
    if (id == null) return;
    SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _callback = null;
  }

  Iterable<MapEntry<int, AnteprimeGiorno>> _preparaGiorni(
    MonthGridGeometry geometria,
    Map<DateTime, List<EventOccurrence>> eventi,
    Map<DateTime, List<Todo>> todo,
    Map<DateTime, int> conteggi,
    double spazio,
    TextStyle testo,
    double larghezza,
    TextScaler scaler,
    Color tenue,
    CategoryController? categorie,
    Color Function(EventOccurrence) coloreEvento,
    Color Function(Todo) coloreTodo,
  ) sync* {
    final riepilogo = testo.copyWith(color: tenue);
    for (var i = 0; i < geometria.giorni; i++) {
      if (_giorni.containsKey(i)) continue;
      final giorno = geometria.giornoA(i);
      if (giorno.month != geometria.mese.month) continue;
      final occorrenze = eventi[giorno] ?? const [];
      final daFare = todo[giorno] ?? const [];
      final totale = occorrenze.length + (conteggi[giorno] ?? 0);
      if (totale == 0) continue;
      final righe = <RigaAnteprimaMese>[];
      for (var j = 0; j < 3 && righe.length < 3; j++) {
        if (j < occorrenze.length) {
          final evento = occorrenze[j];
          righe.add(RigaAnteprimaMese.prepara(
            evento.title,
            emoji:
                categorie?.byIds(evento.event.categoryIds).firstOrNull?.emoji,
            todo: false,
            colore: coloreEvento(evento),
            larghezza: larghezza,
            testo: testo,
            scala: scaler,
            righe: totale <= 2 ? 2 : 1,
          ));
        }
        if (j < daFare.length && righe.length < 3) {
          final attivita = daFare[j];
          righe.add(RigaAnteprimaMese.prepara(
            attivita.title,
            emoji: categorie?.byIds(attivita.categoryIds).firstOrNull?.emoji,
            todo: true,
            colore: coloreTodo(attivita),
            larghezza: larghezza,
            testo: testo,
            scala: scaler,
            righe: totale <= 2 ? 2 : 1,
          ));
        }
      }

      var altezza = righe.fold(0.0, (totale, riga) => totale + riga.altezza);
      TextPainter? altre;
      while (true) {
        altre?.dispose();
        final mancanti = totale - righe.length;
        altre = mancanti == 0
            ? null
            : _paragrafo('+$mancanti', riepilogo, scaler, larghezza, 1);
        if (righe.isEmpty || altezza + (altre?.height ?? 0) <= spazio) break;
        final rimossa = righe.removeLast();
        altezza -= rimossa.altezza;
        rimossa.dispose();
      }
      yield MapEntry(i, AnteprimeGiorno(righe, altre));
    }
  }

  @override
  void dispose() {
    _annulla();
    _libera();
    super.dispose();
  }

  void _libera() {
    _lavoro = null;
    for (final giorno in _giorni.values) {
      giorno.dispose();
    }
    _giorni = const {};
  }
}

class AnteprimeGiorno {
  const AnteprimeGiorno(this.righe, this.altre);

  final List<RigaAnteprimaMese> righe;
  final TextPainter? altre;

  void dispose() {
    for (final riga in righe) {
      riga.dispose();
    }
    altre?.dispose();
  }

  void dipingi(Canvas canvas, Rect spazio, Paint paint) {
    if (spazio.isEmpty) return;
    canvas.save();
    canvas.clipRect(spazio);
    var y = spazio.top;
    for (final riga in righe) {
      if (y >= spazio.bottom) break;
      riga.dipingi(canvas, Offset(spazio.left, y), spazio.width, paint);
      y += riga.altezza;
    }
    altre?.paint(canvas, Offset(spazio.left, y));
    canvas.restore();
  }
}
