import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/calendar/month_grid_geometry.dart';
import '../../features/calendar/month_window.dart';
import '../../features/events/event_provider.dart';
import '../../features/filters/filtro_condiviso.dart';
import '../../features/settings/app_settings_controller.dart';
import '../../features/todos/todo_provider.dart';
import '../../features/todos/todo_windows.dart';
import '../../theme/design_tokens.dart';
import '../shared/date_math.dart';
import '../shared/motion.dart';
import '../shared/scroll_to_top_on_change.dart';
import '../shared/tab_active.dart';
import 'month_cache.dart';
import 'month_cells_cache.dart';
import 'month_grid.dart';
import 'month_grid_cells.dart';
import 'month_header.dart';
import 'month_pager.dart';
import 'month_preload.dart';
import 'month_resize_gesture.dart';
import 'month_window_cache.dart';
import 'month_day_agenda.dart';
import 'month_year_picker.dart';

class MonthView extends StatefulWidget {
  const MonthView({
    super.key,
    required this.focusedDay,
    required this.selectedDay,
    required this.onDaySelected,
    required this.onPageChanged,
    required this.onJumpToMonth,
    required this.onOpenDay,
    required this.modo,
    required this.filtro,
  });

  final DateTime focusedDay;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime> onPageChanged;
  final ValueChanged<DateTime> onJumpToMonth;
  final ValueChanged<DateTime> onOpenDay;
  final TodoInCalendario modo;
  final FiltroCondiviso filtro;
  @override
  State<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<MonthView>
    with SingleTickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();
  late final AnimationController _altezza = AnimationController(vsync: this);
  final _esteso = ValueNotifier(false);
  late final _giornoScelto = ValueNotifier(dateOnly(widget.selectedDay));
  static const double _eventRowHeight = 76;
  late final ScrollToTopOnChange _inCima = ScrollToTopOnChange(_scroll);
  late final PrecaricoDeiMesi _precarico = PrecaricoDeiMesi(
    scalda: _scalda,
    inMovimento: () =>
        _scroll.hasClients && _scroll.position.isScrollingNotifier.value,
  );

  final FinestreDeiMesi _finestre = FinestreDeiMesi();
  final _celle = CelleDeiMesi();
  final CachePerMese<MonthGrid> _pagine = CachePerMese();
  @override
  void didUpdateWidget(MonthView vecchio) {
    super.didUpdateWidget(vecchio);
    _giornoScelto.value = dateOnly(widget.selectedDay);
  }

  @override
  void dispose() {
    _precarico.sospendi();
    _altezza.dispose();
    _esteso.dispose();
    _giornoScelto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scalda(DateTime mese) {
    if (!mounted) return;
    scaldaIlMese(context,
        mese: mese, celle: _celle, finestre: _finestre, filtro: widget.filtro);
  }

  void _seleziona(DateTime giorno) {
    if (dateOnly(giorno) == dateOnly(widget.selectedDay)) return;
    widget.onDaySelected(giorno);
  }

  void _assestaAltezza(bool esteso, {required bool anima}) {
    _esteso.value = esteso;
    final arrivo = esteso ? 1.0 : 0.0;
    if (!anima) {
      _altezza.value = arrivo;
      return;
    }
    final distanza = (arrivo - _altezza.value).abs();
    _altezza.animateTo(
      arrivo,
      duration: AppMotion.controlSelection * distanza.clamp(.55, 1),
      curve: AppMotion.controlCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final focusedDay = widget.focusedDay;
    final selectedDay = widget.selectedDay;
    final animazioni = animationsOn(context);
    _inCima.aggiorna(
      selectedDay: selectedDay,
      focusedDay: focusedDay,
      animate: animazioni,
    );
    final eventProvider = context.read<EventProvider>();
    final todoProvider = context.read<TodoProvider>();
    final filtro = widget.filtro;
    final finestra = _finestre.di(
      mese: focusedDay,
      eventi: eventProvider,
      todo: todoProvider,
      filtro: filtro,
    );
    final giorno = dateOnly(selectedDay);
    final (inizio, fine) = MonthWindow.windowOf(focusedDay);
    final occurrences = !filtro.mostraEventi
        ? const <Never>[]
        : giorno.isBefore(inizio) || giorno.isAfter(fine)
            ? filtro.filtraEventi(eventProvider.occurrencesForDate(giorno))
            : finestra.eventsByDay[giorno] ?? const [];
    final todos = widget.modo != TodoInCalendario.nascosta && filtro.mostraTodo
        ? filtro.filtraTodo(todoProvider.todosForDate(giorno))
        : const <Never>[];
    final cellWidth =
        MediaQuery.sizeOf(context).width / MonthGridGeometry.colonne;
    final misure = MisureMese.di(context, cellWidth: cellWidth);
    final primoGiorno = context
        .select<AppSettingsController, int>((s) => s.primoGiornoSettimana);
    final righe = MonthGridGeometry(
      month: focusedDay,
      primoGiornoSettimana: primoGiorno,
    ).righe;
    final coloreDivisore = Divider.createBorderSide(context).color;
    final oggi = dateOnly(DateTime.now());
    final lontanoDaOggi = dateOnly(selectedDay) != oggi ||
        focusedDay.year != oggi.year ||
        focusedDay.month != oggi.month;
    final intestazione = MonthHeader(
      focusedDay: focusedDay,
      onPrevious: () =>
          widget.onJumpToMonth(DateTime(focusedDay.year, focusedDay.month - 1)),
      onNext: () =>
          widget.onJumpToMonth(DateTime(focusedDay.year, focusedDay.month + 1)),
      onPick: () async {
        final s = await showMonthYearPicker(context, initial: focusedDay);
        if (s != null) widget.onJumpToMonth(s);
      },
      onToday: lontanoDaOggi ? () => widget.onDaySelected(oggi) : null,
      today: oggi,
    );
    final gen = (eventProvider.generazione, todoProvider.generazione);
    final conTodo = widget.modo != TodoInCalendario.nascosta;
    final conTodoInAnteprima = widget.modo == TodoInCalendario.pieni;
    final anteprimeInCompatto = context.select<AppSettingsController, bool>(
      (s) => s.stileMeseCompatto == StileMeseCompatto.anteprime,
    );
    final firmaFiltro = widget.filtro.firma;
    if (TabActive.of(context) && TickerMode.valuesOf(context).enabled) {
      _precarico.programma(focusedDay, (gen, firmaFiltro, conTodo, primoGiorno));
    } else {
      _precarico.sospendi();
    }

    return LayoutBuilder(builder: (context, vincoli) {
      final spazio = (vincoli.maxHeight -
              AppSpacing.touchTarget -
              misure.headerHeight -
              AppSpacing.s)
          .clamp(righe * misure.rowHeight, double.infinity);
      final extra = ((spazio / righe) - misure.rowHeight).clamp(20.0, 48.0);
      final escursione = righe * extra;
      final pagine = <DateTime, MonthGrid>{};
      final righePerMese = <DateTime, int>{focusedDay: righe};

      MonthGrid creaPagina(DateTime mese) {
        final dati = _finestre.di(
          mese: mese,
          eventi: eventProvider,
          todo: todoProvider,
          filtro: widget.filtro,
        );
        return _pagine.di(
          mese: mese,
          firma: (
            dati, oggi, misure.rowHeight, misure.headerHeight, extra, conTodo,
            conTodoInAnteprima, anteprimeInCompatto, primoGiorno, animazioni,
            firmaFiltro, gen,
          ),
          prepara: () => MonthGrid(
            key: ValueKey('mese-${mese.year}-${mese.month}'),
            month: mese,
            selectedDay: _giornoScelto,
            today: oggi,
            eventsByDay: dati.eventsByDay,
            todoCounts: dati.todoCounts,
            todoPreviews: dati.todoPreviews,
            conTodo: conTodo,
            conTodoInAnteprima: conTodoInAnteprima,
            anteprimeInCompatto: anteprimeInCompatto,
            primoGiornoSettimana: primoGiorno,
            celle: _celle,
            animate: animazioni,
            altezzaBase: misure.rowHeight,
            altezzaExtra: extra,
            headerHeight: misure.headerHeight,
            ridimensionamento: _altezza,
            onDaySelected: _seleziona,
            onOpenDay: widget.onOpenDay,
          ),
        );
      }

      double altezzaGriglia(double p) =>
          misure.headerHeight + righe * (misure.rowHeight + extra * p);

      Widget gesto(Widget child) => MonthResizeGesture(
            expanded: _esteso,
            inMovimento: () => _altezza.value > 0 && _altezza.value < 1,
            scroll: _scroll,
            onStart: _altezza.stop,
            onUpdate: (d) {
              if (animazioni) {
                _altezza.value = (_altezza.value + d / escursione).clamp(0, 1);
              }
            },
            onSettle: (e) => _assestaAltezza(e, anima: animazioni),
            child: child,
          );

      return CustomScrollView(controller: _scroll, slivers: [
        SliverToBoxAdapter(
          child: gesto(Column(children: [
            intestazione,
            MonthResizeViewport(
              progresso: _altezza,
              altezza: altezzaGriglia,
              altezzaMassima:
                  misure.headerHeight + 6 * (misure.rowHeight + extra),
              child: MonthPager(
                month: focusedDay,
                animate: animazioni,
                onMonthChanged: widget.onPageChanged,
                altezzaDelMese: (m) =>
                    misure.headerHeight +
                    righePerMese.putIfAbsent(
                          m,
                          () => MonthGridGeometry(
                            month: m,
                            primoGiornoSettimana: primoGiorno,
                          ).righe,
                        ) *
                        (misure.rowHeight + extra),
                itemBuilder: (_, m) =>
                    pagine.putIfAbsent(m, () => creaPagina(m)),
              ),
            ),
          ])),
        ),
        SliverToBoxAdapter(
          child: MonthResizeDivider(progresso: _altezza, colore: coloreDivisore),
        ),
        ...impegniSottoIlMese(
          giorno: selectedDay,
          eventi: occurrences,
          todo: todos,
          compatta: widget.modo == TodoInCalendario.compatta,
        ),
        SliverToBoxAdapter(
          child: MonthResizeSpacer(
            progresso: _altezza,
            altezza: altezzaGriglia,
            occupato: occurrences.length * _eventRowHeight,
          ),
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: AppSpacing.calendarActionsClearance),
        ),
      ]);
    });
  }
}
