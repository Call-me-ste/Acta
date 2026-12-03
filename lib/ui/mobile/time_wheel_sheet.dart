import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/acta_time_format.dart';
import '../shared/motion.dart';

Future<TimeOfDay?> showActaTimeWheel(
  BuildContext context, {
  required TimeOfDay initial,
  String title = 'Scegli l’orario',
}) {
  final use24Hours = use24HourTime(
    context,
    context.read<AppSettingsController?>()?.timeFormat,
  );
  return showActaSheet<TimeOfDay>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _TimeWheelSheet(
      initial: initial,
      title: title,
      use24Hours: use24Hours,
    ),
  );
}

class _TimeWheelSheet extends StatefulWidget {
  const _TimeWheelSheet({
    required this.initial,
    required this.title,
    required this.use24Hours,
  });

  final TimeOfDay initial;
  final String title;
  final bool use24Hours;

  @override
  State<_TimeWheelSheet> createState() => _TimeWheelSheetState();
}

class _TimeWheelSheetState extends State<_TimeWheelSheet> {
  late final _selected = ValueNotifier(widget.initial);
  late final _hours =
      FixedExtentScrollController(initialItem: widget.initial.hour);
  late final _minutes =
      FixedExtentScrollController(initialItem: widget.initial.minute);
  late final _period =
      FixedExtentScrollController(initialItem: widget.initial.hour ~/ 12);
  late int _hourRegion = widget.initial.hour ~/ 12;

  void _selectHour(int index) {
    if (widget.use24Hours) {
      _selected.value = _selected.value.replacing(hour: index);
      return;
    }
    // Scrolling through 11 ↔ 12 changes AM/PM. Choosing AM/PM directly
    // preserves the visible hour and changes how the next region is read.
    final region = index ~/ 12;
    final period = _selected.value.hour ~/ 12;
    final nextPeriod = region == _hourRegion ? period : 1 - period;
    _hourRegion = region;
    _selected.value =
        _selected.value.replacing(hour: index % 12 + 12 * nextPeriod);
    if (nextPeriod != period && _period.hasClients) {
      _period.jumpToItem(nextPeriod);
    }
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _period.dispose();
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = (scaler.scale(27) + 22).clamp(52.0, 86.0).toDouble();
    final number = theme.textTheme.titleLarge!.copyWith(
      color: colors.onSurface,
      fontSize: 27,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final periodStyle = number.copyWith(fontSize: 16);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title,
                style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s),
            SizedBox(
              height: rowHeight * 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        height: rowHeight,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: widget.use24Hours
                            ? (196 + (scaler.scale(27) - 27) * 2)
                                .clamp(196.0, 300.0)
                                .toDouble()
                            : 300,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _wheel(
                              label: 'Ore',
                              controller: _hours,
                              height: rowHeight,
                              style: number,
                              count: 24,
                              looping: true,
                              text: (i) => widget.use24Hours
                                  ? i.toString().padLeft(2, '0')
                                  : (i % 12 == 0 ? 12 : i % 12).toString(),
                              onChange: _selectHour,
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: ExcludeSemantics(
                              child: Text(
                                ':',
                                style: number.copyWith(
                                    color: colors.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _wheel(
                              label: 'Minuti',
                              controller: _minutes,
                              height: rowHeight,
                              style: number,
                              count: 60,
                              looping: true,
                              text: (i) => i.toString().padLeft(2, '0'),
                              onChange: (i) => _selected.value =
                                  _selected.value.replacing(minute: i),
                            ),
                          ),
                          if (!widget.use24Hours)
                            SizedBox(
                              width: (scaler.scale(36) + 18)
                                  .clamp(58.0, 90.0)
                                  .toDouble(),
                              child: _wheel(
                                label: 'AM o PM',
                                controller: _period,
                                height: rowHeight,
                                style: periodStyle,
                                count: 2,
                                text: (i) => i == 0 ? 'AM' : 'PM',
                                onChange: (i) => _selected.value =
                                    _selected.value.replacing(
                                        hour:
                                            _selected.value.hour % 12 + 12 * i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            ValueListenableBuilder<TimeOfDay>(
              valueListenable: _selected,
              builder: (context, time, _) {
                final label =
                    actaTimeLabel(time, use24Hours: widget.use24Hours);
                return FilledButton(
                  onPressed: () => Navigator.pop(context, time),
                  child: Text('Conferma $label'),
                );
              },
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

  Widget _wheel({
    required String label,
    required FixedExtentScrollController controller,
    required double height,
    required TextStyle style,
    required int count,
    required String Function(int) text,
    required ValueChanged<int> onChange,
    bool looping = false,
  }) =>
      Semantics(
        label: label,
        child: CupertinoPicker(
          scrollController: controller,
          itemExtent: height,
          diameterRatio: 2,
          squeeze: 1,
          selectionOverlay: null,
          looping: looping,
          onSelectedItemChanged: onChange,
          children: List.generate(
            count,
            (i) => Center(child: Text(text(i), style: style)),
            growable: false,
          ),
        ),
      );
}
