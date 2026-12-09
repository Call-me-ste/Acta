import 'package:flutter/material.dart';

import '../shared/motion.dart';
import '../shared/picker_tile.dart';
import '../../core/reminders/reminder_leads.dart';
import '../../theme/design_tokens.dart';
import 'item_sound_sheet.dart';

/// Il risultato del foglio promemoria: `leads` null = predefinito,
/// elenco vuoto = nessun promemoria, altrimenti i minuti di anticipo.
class ReminderChoice {
  const ReminderChoice(this.leads, this.sound);

  final List<int>? leads;
  final bool? sound;
}

/// «15 minuti», «1 ora», «1 ora e 30 minuti», «1 giorno».
String leadPhrase(int minutes) {
  if (minutes <= 0) return "all'ora esatta";
  if (minutes < 60) {
    return '$minutes ${minutes == 1 ? 'minuto' : 'minuti'}';
  }
  if (minutes < 1440) {
    final ore = minutes ~/ 60;
    final resto = minutes % 60;
    final testo = '$ore ${ore == 1 ? 'ora' : 'ore'}';
    return resto == 0 ? testo : '$testo e $resto minuti';
  }
  final giorni = minutes ~/ 1440;
  return '$giorni ${giorni == 1 ? 'giorno' : 'giorni'}';
}

/// La riga del form dice **cosa succede**, non «Come impostazioni».
///
/// Il valore resta **corto** (`15 min prima`, non `15 minuti prima`): la riga
/// sta accanto all'etichetta e alla freccia, e con le parole lunghe andava a
/// capo mentre «Ripetizione» restava su una riga sola. Il foglio, dove c'è
/// spazio, usa ancora la frase intera.
String reminderSummary(List<int>? leads, int defaultMinutes) {
  final scelti = leads ?? [defaultMinutes];
  if (scelti.isEmpty) return 'Nessun promemoria';
  return [
    if (scelti.contains(0)) "All'ora esatta",
    for (final minuti in scelti)
      if (minuti > 0) '${leadLabel(minuti)} prima',
  ].join(' · ');
}

/// Il foglio del promemoria: predefinito, nessuno, oppure gli anticipi scelti.
Future<ReminderChoice?> scegliPromemoria(
  BuildContext context, {
  required List<int>? leads,
  required int defaultMinutes,
  required bool? sound,
  required String defaultSound,
  String? fixedReminderTime,
  String? exactTime,
}) {
  return showActaSheet<ReminderChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    builder: (_) => _ReminderSheet(
      leads: leads,
      defaultMinutes: defaultMinutes,
      sound: sound,
      defaultSound: defaultSound,
      fixedReminderTime: fixedReminderTime,
      exactTime: exactTime,
    ),
  );
}

class _ReminderSheet extends StatefulWidget {
  const _ReminderSheet({
    required this.leads,
    required this.defaultMinutes,
    required this.sound,
    required this.defaultSound,
    this.fixedReminderTime,
    this.exactTime,
  });

  final List<int>? leads;
  final int defaultMinutes;
  final bool? sound;
  final String defaultSound;
  final String? fixedReminderTime;
  final String? exactTime;

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  late List<int>? _leads = widget.leads;
  late bool? _sound = widget.sound;

  int get _default =>
      widget.fixedReminderTime == null ? widget.defaultMinutes : 0;

  List<int> get _scelti {
    final leads = _leads;
    if (leads == null) return [_default];
    if (widget.fixedReminderTime != null && leads.isNotEmpty) return const [0];
    return leads;
  }

  void _salvaScelte(Set<int> scelti) {
    setState(() {
      _leads = scelti.length == 1 && scelti.contains(_default)
          ? null
          : (scelti.toList()..sort());
    });
  }

  void _toggle(int minuti, bool acceso) {
    final prossimi = {..._scelti};
    if (acceso) {
      prossimi.add(minuti);
    } else {
      prossimi.remove(minuti);
    }
    _salvaScelte(prossimi);
  }

  Future<void> _aggiungiPersonalizzato() async {
    var minuti = '';
    final scelto = await showActaDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Minuti prima'),
        content: TextField(
          key: const ValueKey('anticipo-personalizzato'),
          onChanged: (valore) => minuti = valore,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            helperText: 'Da 1 a 10080 (una settimana)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              final valore = int.tryParse(minuti.trim());
              if (valore == null ||
                  valore < 1 ||
                  valore > maxReminderLeadMinutes) {
                return;
              }
              Navigator.pop(ctx, valore);
            },
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    if (scelto == null || !mounted) return;
    _salvaScelte({..._scelti, scelto});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fissa = widget.fixedReminderTime;
    final scelti = _scelti;
    final tutti = fissa == null
        ? ({0, _default, ...standardLeads, ...scelti}.toList()..sort())
        : const [0];
    final righe = <Widget>[
      for (final minuti in tutti)
        CheckboxListTile(
          key: ValueKey('anticipo-$minuti'),
          contentPadding: EdgeInsets.zero,
          value: scelti.contains(minuti),
          onChanged: (on) => _toggle(minuti, on ?? false),
          title: Text(fissa ??
              (minuti == 0 ? "All'ora esatta" : '${leadPhrase(minuti)} prima')),
          subtitle: minuti == 0 && fissa == null && widget.exactTime != null
              ? Text(widget.exactTime!)
              : null,
        ),
      if (fissa == null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.add),
          title: const Text('Minuti personalizzati…'),
          onTap: _aggiungiPersonalizzato,
        ),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.l,
          0,
          AppSpacing.l,
          AppSpacing.l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Promemoria', style: theme.textTheme.titleMedium),
            CheckboxListTile(
              key: const ValueKey('nessun-promemoria'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Nessun promemoria'),
              value: scelti.isEmpty,
              onChanged: (on) => _salvaScelte(on == true ? {} : {_default}),
            ),
            const SizedBox(height: AppSpacing.s),
            Flexible(
              child: ListView.builder(
                key: const ValueKey('elenco-promemoria'),
                shrinkWrap: true,
                itemCount: righe.length,
                itemBuilder: (_, indice) => righe[indice],
              ),
            ),
            PickerTile(
              icon: Icons.volume_up_outlined,
              label: 'Suono',
              value: soundSummary(_sound, widget.defaultSound),
              onTap: () async {
                final choice = await scegliSuono(
                  context,
                  sound: _sound,
                  defaultSound: widget.defaultSound,
                );
                if (choice != null && mounted) {
                  setState(() => _sound = choice.sound);
                }
              },
            ),
            const SizedBox(height: AppSpacing.s),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, ReminderChoice(_leads, _sound)),
              child: const Text('Fatto'),
            ),
          ],
        ),
      ),
    );
  }
}
