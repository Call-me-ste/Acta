import 'package:flutter/material.dart';

import '../../core/reminders/reminder_leads.dart';
import '../../theme/design_tokens.dart';
import '../shared/motion.dart';
import 'acta_wheel.dart';

Future<int?> showReminderLeadWheel(BuildContext context) => showActaSheet<int>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      builder: (_) => const _ReminderLeadWheel(),
    );

class _ReminderLeadWheel extends StatefulWidget {
  const _ReminderLeadWheel();

  @override
  State<_ReminderLeadWheel> createState() => _ReminderLeadWheelState();
}

class _ReminderLeadWheelState extends State<_ReminderLeadWheel> {
  static const _units = ['Minuti', 'Ore', 'Giorni'];
  static const _factors = [1, 60, 1440];
  final _amount = FixedExtentScrollController(initialItem: 4);
  final _unit = FixedExtentScrollController();
  int _value = 5;
  int _index = 0;

  int get _limit => maxReminderLeadMinutes ~/ _factors[_index];

  void _selectUnit(int index) {
    if (_index == index) return;
    setState(() {
      _index = index;
      if (_value > _limit) {
        _value = _limit;
        if (_amount.hasClients) _amount.jumpToItem(_value - 1);
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = (MediaQuery.textScalerOf(context).scale(24) + 22)
        .clamp(50.0, 86.0)
        .toDouble();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Anticipo personalizzato',
                style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s),
            SizedBox(
              height: height * 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        height: height,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ActaWheel(
                          label: 'Quantità',
                          controller: _amount,
                          height: height,
                          style: theme.textTheme.titleLarge!.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          count: _limit,
                          text: (i) => '${i + 1}',
                          onChange: (i) {
                            if (i < _limit) _value = i + 1;
                          },
                        ),
                      ),
                      Expanded(
                        child: ActaWheel(
                          label: 'Unità',
                          controller: _unit,
                          height: height,
                          style: theme.textTheme.titleMedium!,
                          count: _units.length,
                          text: (i) => _units[i],
                          onChange: _selectUnit,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, _value * _factors[_index]),
              child: const Text('Aggiungi'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla'),
            ),
          ],
        ),
      ),
    );
  }
}
