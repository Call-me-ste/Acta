import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/todos/todo_filter.dart';
import '../../features/todos/todo_entry.dart';
import '../../features/todos/todo_filter_controller.dart';
import '../../features/todos/todo_provider.dart';
import '../../features/todos/todo_selection.dart';
import '../../theme/design_tokens.dart';
import '../shared/due_date_label.dart';
import '../shared/empty_state.dart';
import '../shared/tab_active.dart';
import 'item_sheet.dart';
import 'row_collapse.dart';
import 'todo_selection_bar.dart';
import 'todo_header.dart';
import 'todo_rows.dart';

/// La scheda Todo: un'intestazione che dice dove sei e l'elenco con gli scaduti
/// sopra e i completati sotto. La creazione passa dal pulsante Nuovo.
class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  /// Le due fasce: aperte o chiuse. Lo stato sta **qui** e non nella fascia (e'
  /// la lista a decidere quali righe mettere: renderle tutte costa 23 ms). Gli
  /// scaduti partono **chiusi** (richiesta, ogni vista): si aprono al tocco.
  bool _scadutiAperti = false;
  bool _completatiAperti = false;

  /// Quale fascia si sta **chiudendo**: le sue prime righe restano in scena il
  /// tempo dell'animazione, poi spariscono. Senza, la chiusura sarebbe un salto.
  String? _chiudo;

  // La generazione cambia con i dati. Le aperture delle fasce aggiornano
  // solo le righe, senza ripassare tutti i To do ad ogni frame o selezione.
  (TodoProvider, int, TodoFilter, DateTime)? _chiaveDati;
  final _scaduti = <TodoEntry>[];
  final _visibili = <TodoEntry>[];
  final _completati = <TodoEntry>[];
  (bool, bool, String?)? _chiaveFasce;
  List<RigaElenco>? _righe;

  static const int _maxCompletati = 10;

  void _aggiornaDati(TodoProvider provider, TodoFilter filtro, DateTime oggi) {
    final chiave = (provider, provider.generazione, filtro, oggi);
    if (_chiaveDati == chiave) return;
    _chiaveDati = chiave;
    _righe = null;
    _scaduti.clear();
    _visibili.clear();
    _completati.clear();
    for (final todo in provider.todos) {
      final voce = TodoEntry.of(todo, provider);
      if (voce.pastSegment) continue;
      final scadenza = voce.due;
      if (voce.done) {
        if (_completati.length < _maxCompletati &&
            filtro.passesCategoriesAndPriorities(todo)) {
          _completati.add(voce);
        }
      } else if (scadenza != null && isOverdue(scadenza, from: oggi)) {
        _scaduti.add(voce);
      } else if (filtro.matches(todo, done: false, today: oggi)) {
        _visibili.add(voce);
      }
    }
  }

  /// Apre o chiude una fascia. Chiudendola le prime righe si animano e **dopo** la
  /// lista si aggiorna senza di loro; le altre spariscono subito (non si vedono, e
  /// costruirle tutte per animarle era il costo da 23 ms che questa pagina evita).
  void _apriChiudi(String fascia, bool aperta) {
    setState(() {
      if (fascia == 'scaduti') {
        _scadutiAperti = aperta;
      } else {
        _completatiAperti = aperta;
      }
      _chiudo = aperta ? null : fascia;
    });
    if (aperta) return;

    Future<void>.delayed(
      // Un margine **proporzionale**, non un `+ 20 ms` scritto a mano: le durate
      // vengono dai token, e `architecture_test` lo pretende (giustamente).
      RigaCheSiChiude.durata * 1.1,
      () {
        if (mounted && _chiudo == fascia) setState(() => _chiudo = null);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<TodoProvider>();
    final filterController = context.read<TodoFilterController>();
    return Scaffold(
      // Intestazione vuota: il nome della sezione e' gia' nella barra di
      // navigazione in basso.
      appBar: AppBar(toolbarHeight: 0, elevation: 0),
      body: AscoltatoriSeAttivo(
        notifiers: [provider, filterController],
        builder: (context) {
          final now = DateTime.now();
          _aggiornaDati(
            provider,
            filterController.filter,
            DateTime(now.year, now.month, now.day),
          );
          final nienteDaMostrare =
              _visibili.isEmpty && _scaduti.isEmpty && _completati.isEmpty;
          final fasce = (_scadutiAperti, _completatiAperti, _chiudo);
          if (_righe == null || _chiaveFasce != fasce) {
            _chiaveFasce = fasce;
            _righe = _vociDellElenco(_scaduti, _visibili, _completati);
          }
          final righe = _righe!;
          // Chi e' selezionato: cambia la barra e basta — le righe hanno il loro
          // `Selector`, quindi qui non si ricostruiscono tutte a ogni tocco.
          final selezione = context.watch<SelezioneDeiTodo>();

          return Column(
            children: [
              const SizedBox(height: AppSpacing.s),
              // Con la selezione aperta la barra contestuale prende il posto
              // dell'aggiunta rapida e dell'intestazione: adesso si sta scegliendo,
              // non scrivendo.
              if (selezione.attiva)
                TodoSelectionBar(
                  visibili: [
                    for (final voce in [
                      ..._scaduti,
                      ..._visibili,
                      ..._completati
                    ])
                      voce.todo.id,
                  ],
                )
              else ...[
                TodoHeader(count: _visibili.length),
              ],
              Expanded(
                // Lo stato vuoto sta **qui** e non dentro la lista: prende
                // l'altezza che trova, e dentro una lista (altezza sciolta)
                // chiederebbe un'altezza infinita. E' la seconda volta che ci
                // inciampo: la lista non e' il posto di una cosa che vuole
                // riempire lo spazio.
                child: nienteDaMostrare
                    ? EmptyState(
                        icon: Icons.checklist_outlined,
                        message: provider.todos.isEmpty
                            ? 'Nessun To do'
                            : 'Nessun To do in questa vista',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        itemCount: righe.length,
                        itemBuilder: (context, indice) =>
                            costruisciRiga(context, righe[indice]),
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nuovo To do',
        onPressed: () => showItemForm(
          context,
          type: ItemType.todo,
          day: DateTime.now(),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Le righe **descritte**: intestazioni e todo. I widget si costruiscono nel
  /// `ListView.builder`, solo quando entrano nello schermo.
  List<RigaElenco> _vociDellElenco(
    List<TodoEntry> scaduti,
    List<TodoEntry> visibili,
    List<TodoEntry> completati,
  ) {
    return [
      if (scaduti.isNotEmpty)
        RigaIntestazione(
          titolo: 'Scaduti',
          icona: Icons.warning_amber,
          count: scaduti.length,
          open: _scadutiAperti,
          onToggle: () => _apriChiudi('scaduti', !_scadutiAperti),
          errore: true,
        ),
      // In chiusura le prime righe restano per l'animazione; le altre spariscono
      // subito, senza essere costruite.
      for (final (indice, voce) in scaduti.indexed)
        if (_scadutiAperti)
          RigaTodo(voce)
        else if (_chiudo == 'scaduti' && indice < RigaCheSiChiude.quante)
          RigaTodo(voce, chiusura: true),
      for (final voce in visibili) RigaTodo(voce),
      if (completati.isNotEmpty)
        RigaIntestazione(
          titolo: 'Completati',
          icona: Icons.check_circle_outline,
          count: completati.length,
          open: _completatiAperti,
          onToggle: () => _apriChiudi('completati', !_completatiAperti),
        ),
      for (final (indice, voce) in completati.indexed)
        if (_completatiAperti)
          RigaTodo(voce)
        else if (_chiudo == 'completati' && indice < RigaCheSiChiude.quante)
          RigaTodo(voce, chiusura: true),
      const RigaSpazio(),
    ];
  }
}
