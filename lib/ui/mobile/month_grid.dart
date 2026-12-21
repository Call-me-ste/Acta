import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/calendar/month_grid_geometry.dart';
import '../../features/events/domain/event_occurrence.dart';
import '../../features/todos/domain/todo.dart';
import '../../theme/design_tokens.dart';
import '../shared/event_colors.dart';
import 'month_cells_cache.dart';
import 'month_grid_cells.dart';
import 'month_grid_painter.dart';
import 'month_grid_touch.dart';
import 'month_previews.dart';

/// Una sola tela e un solo strato di interazione per ciascun mese.
class MonthGrid extends StatefulWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.today,
    required this.eventsByDay,
    required this.todoCounts,
    required this.todoPreviews,
    required this.conTodo,
    this.conTodoInAnteprima = false,
    this.anteprimeInCompatto = false,
    this.primoGiornoSettimana = DateTime.monday,
    required this.celle,
    required this.animate,
    required this.altezzaBase,
    required this.altezzaExtra,
    required this.headerHeight,
    required this.ridimensionamento,
    required this.onDaySelected,
    required this.onOpenDay,
  });

  final DateTime month;

  /// Il giorno scelto: il suo cerchio si accende.
  final ValueListenable<DateTime> selectedDay;

  /// Oggi: numero colorato e in grassetto, senza cerchio (se non è scelto).
  final DateTime today;

  /// Gli eventi del mese, per giorno (`MonthWindow.eventsByDay`).
  final Map<DateTime, List<EventOccurrence>> eventsByDay;

  /// Quanti todo non fatti cadono in ogni giorno (`MonthWindow.todoCounts`).
  final Map<DateTime, int> todoCounts;
  final Map<DateTime, List<Todo>> todoPreviews;

  /// Se i todo si vedono nel calendario: con la modalita' «nascosta» i pallini
  /// non si disegnano. Entra nella **firma** delle celle, perche' altrimenti
  /// quelle gia' in memoria continuerebbero a mostrarli; con i conteggi vuoti il
  /// disegno non cambia da solo, quindi la decisione sta in un posto solo.
  final bool conTodo;

  final bool conTodoInAnteprima;

  final bool anteprimeInCompatto;

  final int primoGiornoSettimana;

  final CelleDeiMesi celle;

  final bool animate;

  /// Altezza di una riga e della fascia dei nomi: le decide la vista, che sa
  /// quanto è grande il testo.
  final double altezzaBase;
  final double altezzaExtra;
  final double headerHeight;
  final Animation<double> ridimensionamento;

  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime> onOpenDay;

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<MonthGrid>
    with SingleTickerProviderStateMixin {
  final _anteprime = AnteprimeMese();

  /// L'evidenza del giorno scelto, da 0 a 1: si accende sul nuovo e si spegne sul
  /// vecchio, invece di saltare.
  late final AnimationController _evidenza = AnimationController(
    vsync: this,
    value: 1,
  );

  late MonthGridGeometry _giorniDelMese = MonthGridGeometry(
    month: widget.month,
    primoGiornoSettimana: widget.primoGiornoSettimana,
  );
  late int _selezionato;
  Map<int, double> _partenza = const {};

  List<TextPainter>? _nomi;
  TextStyle? _stileNomi;
  int? _inizioNomi;

  @override
  void initState() {
    super.initState();
    _selezionato = _giorniDelMese.indiceDi(widget.selectedDay.value);
    widget.selectedDay.addListener(_aggiornaSelezione);
  }

  @override
  void didUpdateWidget(MonthGrid vecchio) {
    super.didUpdateWidget(vecchio);
    if (vecchio.primoGiornoSettimana != widget.primoGiornoSettimana ||
        vecchio.month != widget.month) {
      _giorniDelMese = MonthGridGeometry(
        month: widget.month,
        primoGiornoSettimana: widget.primoGiornoSettimana,
      );
      _selezionato = _giorniDelMese.indiceDi(widget.selectedDay.value);
      _partenza = const {};
    }
    if (vecchio.selectedDay == widget.selectedDay) return;
    vecchio.selectedDay.removeListener(_aggiornaSelezione);
    widget.selectedDay.addListener(_aggiornaSelezione);
    _aggiornaSelezione();
  }

  void _aggiornaSelezione() {
    final nuovo = _giorniDelMese.indiceDi(widget.selectedDay.value);
    if (_selezionato == nuovo) return;
    _partenza = _intensita();
    _selezionato = nuovo;
    _evidenza.duration = widget.animate ? AppMotion.normal : Duration.zero;
    _evidenza.forward(from: 0);
  }

  Map<int, double> _intensita() {
    final progresso = _evidenza.value;
    return {
      if (progresso < 1)
        for (final entry in _partenza.entries)
          if (entry.key != _selezionato && entry.value * (1 - progresso) > .01)
            entry.key: entry.value * (1 - progresso),
      if (_selezionato >= 0)
        _selezionato:
            progresso + (_partenza[_selezionato] ?? 0) * (1 - progresso),
    };
  }

  @override
  void dispose() {
    widget.selectedDay.removeListener(_aggiornaSelezione);
    _anteprime.dispose();
    _evidenza.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stili = StiliDelMese.di(theme, scheme);
    final palette = activePalette(context);

    final layout = LayoutBuilder(
      builder: (context, vincoli) {
        final larghezza = vincoli.maxWidth / MonthGridGeometry.colonne;
        final misure = MisureMese.di(
          context,
          cellWidth: larghezza,
        );
        final geometria = MonthGridGeometry(
          month: widget.month,
          cellWidth: larghezza,
          rowHeight: widget.altezzaBase,
          headerHeight: widget.headerHeight,
          primoGiornoSettimana: widget.primoGiornoSettimana,
        );

        if (_nomi == null ||
            _stileNomi != stili.nomi ||
            _inizioNomi != widget.primoGiornoSettimana) {
          _nomi = nomiDeiGiorni(geometria, stili.nomi);
          _stileNomi = stili.nomi;
          _inizioNomi = widget.primoGiornoSettimana;
        }

        final celle = widget.celle.di(
          mese: widget.month,
          oggi: widget.today,
          eventi: widget.eventsByDay,
          conteggi: widget.conTodo ? widget.todoCounts : const {},
          stili: stili,
          scheme: scheme,
          palette: palette,
          larghezzaNumero: misure.latoNumero,
          primoGiornoSettimana: widget.primoGiornoSettimana,
        );
        final anteprime = _anteprime.prepara(
          context,
          attiva: TickerMode.valuesOf(context).enabled,
          geometria: geometria,
          eventi: widget.eventsByDay,
          todo: widget.conTodoInAnteprima ? widget.todoPreviews : const {},
          conteggi: widget.conTodoInAnteprima ? widget.todoCounts : const {},
          spazio: widget.altezzaBase +
              widget.altezzaExtra -
              misure.latoNumero -
              GrigliaDelMese.spazioAnteprime,
        );
        final movimento = widget.ridimensionamento;
        var progressoGeometria = 0.0;
        var geometriaCorrente = geometria;
        MonthGridGeometry posizioneCelle() {
          final progresso = movimento.value;
          if (progresso != progressoGeometria) {
            progressoGeometria = progresso;
            geometriaCorrente = MonthGridGeometry(
              month: geometria.mese,
              cellWidth: geometria.cellWidth,
              rowHeight: widget.altezzaBase + widget.altezzaExtra * progresso,
              headerHeight: geometria.headerHeight,
              primoGiornoSettimana: widget.primoGiornoSettimana,
            );
          }
          return geometriaCorrente;
        }

        final numeriScelti = <int, TextPainter>{};
        return ToccoDelMese(
          geometria: posizioneCelle,
          onDaySelected: widget.onDaySelected,
          onOpenDay: widget.onOpenDay,
          child: (context, premuto) => AnimatedBuilder(
            animation: _evidenza,
            builder: (context, _) => CustomPaint(
              size: Size(vincoli.maxWidth, vincoli.maxHeight),
              painter: GrigliaDelMese(
                posizioneCelle: posizioneCelle,
                movimento: movimento,
                anteprimePronte: _anteprime,
                giorni: _conEvidenza(
                    celle, numeriScelti, stili, scheme, misure.latoNumero),
                anteprime: anteprime,
                nomi: _nomi!,
                coloreCerchio: scheme.primaryFixed,
                coloreBadge: scheme.surfaceContainerHighest,
                coloreIconaBadge: scheme.onSurfaceVariant,
                anteprimeInCompatto: widget.anteprimeInCompatto,
                latoNumero: misure.latoNumero,
                sfondoSettimane: scheme.surfaceContainerHigh,
                premuto: premuto,
                coloreTinta: scheme.onSurface.withValues(alpha: 0.12),
              ),
            ),
          ),
        );
      },
    );
    return RepaintBoundary(child: layout);
  }

  List<GiornoPronto> _conEvidenza(
    List<GiornoPronto> celle,
    Map<int, TextPainter> numeriScelti,
    StiliDelMese stili,
    ColorScheme scheme,
    double larghezza,
  ) {
    final intensita = _intensita();
    if (intensita.isEmpty) return celle;
    final risultato = List<GiornoPronto>.of(celle);
    for (final MapEntry(key: indice, value: valore) in intensita.entries) {
      if (valore <= 0) continue;
      final cella = celle[indice];
      final numero = valore < .5
          ? cella.numero
          : numeriScelti.putIfAbsent(
              indice,
              () => misura(
                '${_giorniDelMese.giornoA(indice).day}',
                stili.numero.copyWith(
                  color: scheme.onPrimaryFixed,
                  fontWeight: FontWeight.w600,
                ),
                larghezzaMassima: larghezza,
              ),
            );
      risultato[indice] = cella.conEvidenza(valore, numero);
    }
    return risultato;
  }
}
