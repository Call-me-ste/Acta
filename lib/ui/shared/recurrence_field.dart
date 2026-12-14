import 'package:flutter/material.dart';

import '../../features/recurrence/domain/recurrence_label.dart';
import '../../features/recurrence/domain/recurrence_rule.dart';
import '../../theme/design_tokens.dart';
import 'form_section_title.dart';
import 'custom_recurrence_sheet.dart';

/// Scelta della ricorrenza, condivisa dal form evento e da quello todo.
///
/// I preset sono le frasi che si usano davvero ("ogni giorno", "feriali",
/// "ogni lun, mer, ven"); l'etichetta sotto è **derivata** dalla regola, così
/// quello che si legge è esattamente quello che verrà salvato.
class RecurrenceField extends StatefulWidget {
  const RecurrenceField({
    super.key,
    required this.rule,
    required this.anchor,
    required this.onChanged,
    this.showTitle = true,
    this.closeOnSelect = false,
  });

  final RecurrenceRule? rule;

  /// Data di partenza della serie: serve all'etichetta ("ogni mese il 15") e al
  /// giorno proposto quando si scelgono i giorni a mano.
  final DateTime anchor;

  final ValueChanged<RecurrenceRule?> onChanged;

  /// Il titolo di sezione: si spegne quando il campo vive dentro un foglio che
  /// ha già il suo.
  final bool showTitle;

  /// Nel foglio, una scelta standard chiude subito — come Promemoria e Suono.
  /// «Personalizzato» resta aperto per impostare intervallo e giorni.
  final bool closeOnSelect;

  @override
  State<RecurrenceField> createState() => _RecurrenceFieldState();
}

enum _Mode { none, daily, weekdays, weekly, biweekly, monthly, yearly, custom }

class _RecurrenceFieldState extends State<RecurrenceField> {
  late _Mode _mode = _modeOf(widget.rule);
  late RecurrenceRule? _currentRule = widget.rule;

  static _Mode _modeOf(RecurrenceRule? rule) {
    if (rule == null) return _Mode.none;
    if (rule.until != null ||
        rule.count != null ||
        rule.offsetDays != 0 ||
        (rule.frequency != RecurrenceFrequency.weekly && rule.interval != 1)) {
      return _Mode.custom;
    }
    return switch (rule.frequency) {
      RecurrenceFrequency.daily => _Mode.daily,
      RecurrenceFrequency.monthly => _Mode.monthly,
      RecurrenceFrequency.yearly => _Mode.yearly,
      RecurrenceFrequency.weekly => switch (rule.weekdays) {
          final days when days.isEmpty && rule.interval == 1 => _Mode.weekly,
          final days when days.isEmpty && rule.interval == 2 => _Mode.biweekly,
          final days
              when rule.interval == 1 &&
                  days.length == Weekdays.mondayToFriday.length &&
                  days.containsAll(Weekdays.mondayToFriday) =>
            _Mode.weekdays,
          _ => _Mode.custom,
        },
    };
  }

  RecurrenceRule? _ruleFor(_Mode mode) {
    return switch (mode) {
      _Mode.none => null,
      _Mode.daily => const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      _Mode.weekdays => const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          weekdays: Weekdays.mondayToFriday,
        ),
      _Mode.weekly =>
        const RecurrenceRule(frequency: RecurrenceFrequency.weekly),
      _Mode.biweekly => const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          interval: 2,
        ),
      _Mode.custom => _currentRule,
      _Mode.monthly =>
        const RecurrenceRule(frequency: RecurrenceFrequency.monthly),
      _Mode.yearly =>
        const RecurrenceRule(frequency: RecurrenceFrequency.yearly),
    };
  }

  static const List<(_Mode, String)> _voci = [
    (_Mode.none, 'Non si ripete'),
    (_Mode.daily, 'Ogni giorno'),
    (_Mode.weekdays, 'Feriali'),
    (_Mode.weekly, 'Ogni settimana'),
    (_Mode.biweekly, 'Ogni 2 settimane'),
    (_Mode.monthly, 'Ogni mese'),
    (_Mode.yearly, 'Ogni anno'),
    (_Mode.custom, 'Personalizzato'),
  ];

  Future<void> _select(_Mode mode) async {
    final rule = mode == _Mode.custom
        ? await chooseCustomRecurrence(context, _currentRule, widget.anchor)
        : (mode == _mode ? _currentRule : _ruleFor(mode));
    if (!mounted || (mode == _Mode.custom && rule == null)) return;
    setState(() {
      _mode = mode;
      _currentRule = rule;
    });
    widget.onChanged(rule);
    if (widget.closeOnSelect) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = recurrenceLabel(_currentRule, anchor: widget.anchor);

    // Il foglio è già scorrevole, ma il campo si usa anche da solo nei test e
    // in un contenitore basso: così l'elenco non trabocca mai. Dentro il foglio
    // il genitore dà altezza non vincolata e resta lui a scorrere.
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showTitle)
            const FormSectionTitle('Ricorrenza', icon: Icons.repeat),
          // Stessa forma di Promemoria e Suono: **elenco a righe**, con la spunta
          // a destra. Niente chip affiancate: erano un'altra grammatica.
          for (final voce in _voci)
            ListTile(
              key: ValueKey('recurrence-${voce.$1.name}'),
              contentPadding: EdgeInsets.zero,
              title: Text(voce.$2),
              trailing: _mode == voce.$1
                  ? Icon(
                      Icons.check_circle,
                      color: theme.colorScheme.primary,
                    )
                  : null,
              onTap: () => _select(voce.$1),
            ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s),
            Text(
              label,
              key: const ValueKey('recurrence-label'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
