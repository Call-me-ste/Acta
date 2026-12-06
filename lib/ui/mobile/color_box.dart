import 'package:flutter/material.dart';

import '../../theme/design_tokens.dart';

/// La **casella** con cui si sceglie un colore: la tinta, un contenuto dentro e il
/// nome sotto.
///
/// Una classe sola per le due caselle del foglio — un colore pronto e «il mio
/// colore» — perche' sono la stessa cosa con due contenuti diversi: stesso
/// riquadro, stessa misura, stesso tocco. Cambia solo il bordo: spesso per il
/// tema che si sta guardando, sottile per la casella che apre la ruota (li' non
/// c'e' una tinta da mostrare ma una scelta da fare).
class ColorBox extends StatelessWidget {
  const ColorBox({
    super.key,
    required this.colore,
    this.contenuto,
    required this.etichetta,
    required this.onTap,
    this.attiva = false,
    this.conBordo = false,
    this.etichettaCompleta = false,
  });

  final Color colore;
  final Widget? contenuto;
  final String etichetta;
  final VoidCallback onTap;

  /// Vero per il tema che si sta guardando.
  final bool attiva;

  /// Vero per la casella che apre la ruota.
  final bool conBordo;
  final bool etichettaCompleta;

  /// La misura della casella: 56 px — un bersaglio comodo anche col testo
  /// ingrandito, e sette per riga su un telefono normale.
  static const double lato = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stile = theme.textTheme.labelSmall;
    var larghezza = lato;
    if (etichettaCompleta) {
      final misura = TextPainter(
        text: TextSpan(text: etichetta, style: stile),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      larghezza = (misura.width.ceilToDouble() + AppSpacing.s)
          .clamp(lato, double.infinity);
      misura.dispose();
    }
    final bordo = attiva
        ? Border.all(color: scheme.onSurface, width: 3)
        : conBordo
            ? Border.all(color: scheme.outline)
            : Border.all(color: Colors.transparent, width: 3);

    return Semantics(
      button: true,
      selected: attiva,
      label: etichetta,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: SizedBox(
          width: larghezza,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: lato,
                height: lato,
                decoration: BoxDecoration(
                  color: colore,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: bordo,
                ),
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.only(bottom: AppSpacing.s),
                child: contenuto,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                etichetta,
                maxLines: etichettaCompleta ? null : 1,
                overflow: etichettaCompleta
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: stile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
