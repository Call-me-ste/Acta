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
    scaldaIlMese(
      context,
      mese: mese,
      celle: _celle,
      finestre: _finestre,
      filtro: widget.filtro,
    );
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
    final extra = (MediaQuery.sizeOf(context).height * .06).clamp(20.0, 48.0);
    final righe = MonthGridGeometry(month: focusedDay).righe;
    final escursione = righe * extra;
    final coloreDivisore = Divider.createBorderSide(context).color;
    final intestazione = MonthHeader(
      focusedDay: focusedDay,
      onPrevious: () => widget.onJumpToMonth(
        DateTime(focusedDay.year, focusedDay.month - 1),
      ),
      onNext: () => widget.onJumpToMonth(
        DateTime(focusedDay.year, focusedDay.month + 1),
      ),
      onPick: () async {
        final scelto = await showMonthYearPicker(
          context,
          initial: focusedDay,
        );
        if (scelto != null) widget.onJumpToMonth(scelto);
      },
    );
    final pagine = <DateTime, MonthGrid>{};
    final righePerMese = <DateTime, int>{focusedDay: righe};
    final oggi = dateOnly(DateTime.now());
    final generazione = (eventProvider.generazione, todoProvider.generazione);
    final conTodo = widget.modo != TodoInCalendario.nascosta;
    final firmaFiltro = widget.filtro.firma;
    if (TabActive.of(context) && TickerMode.valuesOf(context).enabled) {
      _precarico.programma(focusedDay, (generazione, firmaFiltro, conTodo));
    } else {
      _precarico.sospendi();
    }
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
          dati,
          oggi,
          misure.rowHeight,
          misure.headerHeight,
          extra,
          conTodo,
          animazioni,
          firmaFiltro,
          generazione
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
          celle: _celle,
          animate: animazioni,
          altezzaBase: misure.rowHeight,
          altezzaExtra: extra,
          headerHeight: misure.headerHeight,
          ridimensionamento: _altezza,
          onDaySelected: _seleziona,
          onOpenDay: (giorno) => widget.onOpenDay(giorno),
        ),
      );
    }

    double altezzaGriglia(double progresso) =>
        misure.headerHeight + righe * (misure.rowHeight + extra * progresso);

    Widget gesto(Widget child, {bool fineGriglia = false}) =>
        MonthResizeGesture(
          expanded: _esteso,
          fineGriglia: fineGriglia,
          inMovimento: () => _altezza.value > 0 && _altezza.value < 1,
          scroll: _scroll,
          onStart: _altezza.stop,
          onUpdate: (delta) {
            if (animazioni) {
              _altezza.value =
                  (_altezza.value + delta / escursione).clamp(0.0, 1.0);
            }
          },
          onSettle: (esteso) => _assestaAltezza(esteso, anima: animazioni),
          child: child,
        );

    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverToBoxAdapter(
          child: gesto(
            Column(
              children: [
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
                    altezzaDelMese: (mese) =>
                        misure.headerHeight +
                        righePerMese.putIfAbsent(
                              mese,
                              () => MonthGridGeometry(month: mese).righe,
                            ) *
                            (misure.rowHeight + extra),
                    itemBuilder: (_, mese) =>
                        pagine.putIfAbsent(mese, () => creaPagina(mese)),
                  ),
                ),
              ],
            ),
          ),
        ),
        MonthResizeHandle(
          expanded: _esteso,
          gesture: (child) => gesto(child, fineGriglia: true),
          onClose: () => _assestaAltezza(false, anima: animazioni),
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
      ],
    );
  }
}
