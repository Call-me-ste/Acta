import 'package:flutter/material.dart';

import '../../features/palette/domain/palette.dart';
import '../../theme/color_resolver.dart';
import '../../theme/design_tokens.dart';

/// L'anteprima del tema: una giornata in miniatura — il fondo, una superficie con
/// un evento e un todo, il testo e l'accento.
///
/// Perché esiste: la recensione diceva che «non c'è modo di vedere **l'effetto** di
/// una scelta senza uscire e rientrare nelle schermate». Qui si vede mentre si
/// sceglie: è la prima cosa del foglio del colore, e lo schema che disegna arriva
/// dalla stessa strada dell'app (`AppTheme.schemeFor`), non da un'imitazione.
///
/// I pezzi colorati sono `ColoredBox` con una chiave: così una prova può **leggere**
/// il colore invece di guardarlo.
class ThemePreview extends StatelessWidget {
  const ThemePreview({super.key, required this.scheme, this.palette});

  final ColorScheme scheme;
  final Palette? palette;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('anteprima-fondo'),
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    key: const ValueKey('anteprima-testo'),
                    'Oggi',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                ExcludeSemantics(
                  child: ClipOval(
                    child: ColoredBox(
                      key: const ValueKey('anteprima-accento'),
                      color: scheme.primaryFixed,
                      child: SizedBox.square(
                        dimension: 30,
                        child: Icon(Icons.add,
                            size: 18, color: scheme.onPrimaryFixed),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            // Una superficie con dentro le due cose che l'app mostra davvero.
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.chip),
              child: ColoredBox(
                key: const ValueKey('anteprima-superfici'),
                color: scheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Riga(
                        fondo: scheme.surfaceContainer,
                        indicatore: ColorResolver.elementColor(
                          palette: palette,
                          brightness: scheme.brightness,
                          index: 6,
                        ),
                        testo: scheme.onSurface,
                        titolo: 'Evento',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _Riga(
                        fondo: scheme.surfaceContainerLow,
                        indicatore: ColorResolver.styledElement(
                            const Color(0xFF87C55F), palette),
                        testo: scheme.onSurface,
                        titolo: 'To do',
                        todo: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Riga extends StatelessWidget {
  const _Riga({
    required this.fondo,
    required this.indicatore,
    required this.testo,
    required this.titolo,
    this.todo = false,
  });

  final Color fondo;
  final Color indicatore;
  final Color testo;
  final String titolo;
  final bool todo;

  @override
  Widget build(BuildContext context) {
    final colore = ColorResolver.indicatorOn(indicatore, fondo);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        color: fondo,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            if (todo)
              Icon(
                Icons.radio_button_unchecked,
                key: const ValueKey('anteprima-colore-categoria'),
                color: colore,
                size: 15,
              )
            else
              DecoratedBox(
                key: const ValueKey('anteprima-colore-evento'),
                decoration: BoxDecoration(
                  color: colore,
                  borderRadius: BorderRadius.circular(AppRadius.bar),
                ),
                child: const SizedBox(width: 4, height: 15),
              ),
            const SizedBox(width: AppSpacing.s),
            Flexible(
              child: Text(
                titolo,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: ColorResolver.textOn(testo, fondo),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
