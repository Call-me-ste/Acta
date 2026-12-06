import 'package:flutter/material.dart';

import '../../theme/color_resolver.dart';
import '../../theme/design_tokens.dart';
import 'motion.dart';

/// Il cerchio di spunta di un todo: disegnato da noi, **non** il `Checkbox` di
/// sistema.
///
/// Perche' non `Checkbox`: la sua forma squadrata e' quella dei moduli, mentre
/// qui la spunta deve leggersi come "fatto" a colpo d'occhio, e deve avere il
/// colore dell'elemento. In piu' il riempimento **anima**: quando l'elenco si
/// riordina subito dopo il tocco, la risposta visiva dice che il tocco e'
/// arrivato.
class TodoCheck extends StatelessWidget {
  const TodoCheck({
    super.key,
    required this.done,
    required this.onTap,
    this.color,
    this.surface,
    this.size = 28,
  });

  final bool done;
  final VoidCallback onTap;

  /// Il colore dell'elemento; senza, quello d'accento del tema.
  final Color? color;

  final Color? surface;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fondo = surface ?? scheme.surface;
    final attivo = ColorResolver.indicatorOn(color ?? scheme.primary, fondo);
    final anello = color == null
        ? ColorResolver.indicatorOn(scheme.outline, fondo)
        : attivo;
    final durata = animationsOn(context) ? AppMotion.fast : Duration.zero;

    return Semantics(
      button: true,
      checked: done,
      label: done ? 'Fatto' : 'Da fare',
      child: InkResponse(
        onTap: onTap,
        radius: size,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedContainer(
            duration: durata,
            curve: AppMotion.curve,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? attivo : Colors.transparent,
              border: Border.all(
                color: done ? attivo : anello,
                width: 2,
              ),
            ),
            child: AnimatedScale(
              duration: durata,
              curve: Curves.easeOutBack,
              scale: done ? 1 : 0,
              child: Icon(
                Icons.check,
                size: size * 0.6,
                color: ColorResolver.onColor(attivo),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
