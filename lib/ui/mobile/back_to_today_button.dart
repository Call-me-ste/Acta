import 'package:flutter/material.dart';

/// Icona compatta «Torna a oggi» (`[21]`) pensata per stare nell'intestazione
/// del calendario senza mai coprire celle o eventi su nessuno schermo.
class BackToTodayButton extends StatelessWidget {
  const BackToTodayButton({
    super.key,
    required this.onPressed,
    required this.today,
  });

  final VoidCallback onPressed;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accento = scheme.primary;
    return IconButton(
      key: const ValueKey('torna-a-oggi'),
      onPressed: onPressed,
      tooltip: 'Torna a oggi',
      icon: SizedBox(
        width: 24,
        height: 24,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: accento, width: 1.7),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: accento,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${today.day}',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: accento,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
