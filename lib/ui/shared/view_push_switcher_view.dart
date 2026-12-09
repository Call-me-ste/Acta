import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Una scheda del cambio vista: spostamento, offstage, ticker, sfondo, tocchi e
/// semantica. Estratta da `ViewPushSwitcher` per tenere quel file sotto le 300
/// righe e per lasciare la catena di wrapper **stabile** in un posto solo.
class VistaSpostata extends StatelessWidget {
  const VistaSpostata({
    super.key,
    required this.indice,
    required this.clock,
    required this.position,
    required this.inScena,
    required this.attiva,
    required this.child,
  });

  final int indice;
  final Animation<double>? clock;
  final double Function() position;
  final bool inScena;
  final bool attiva;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surface = Offstage(
      offstage: !inScena,
      child: TickerMode(
        enabled: attiva,
        child: Material(
          // La chiave sta **dentro** lo spostamento: è questa scatola che si
          // muove, ed è questa che i test misurano.
          key: ValueKey('scheda-$indice'),
          // Il foglio è opaco: sotto non c'è niente da vedere. `Material` e non
          // `ColoredBox`: le viste contengono `ListTile`, che dipingono sfondo e
          // schizzi d'inchiostro sul `Material` più vicino.
          color: Theme.of(context).scaffoldBackgroundColor,
          child: IgnorePointer(
            ignoring: !attiva,
            child: ExcludeSemantics(
              excluding: !attiva,
              child: child,
            ),
          ),
        ),
      ),
    );
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return SpostamentoScheda(
      clock: clock,
      posizione: () => Offset(direction * position(), 0),
      child: RepaintBoundary(child: surface),
    );
  }
}

/// Sposta il livello già dipinto. I tick aggiornano il paint e l'hit test
/// senza ricostruire i widget delle schede in movimento.
class SpostamentoScheda extends SingleChildRenderObjectWidget {
  const SpostamentoScheda({
    super.key,
    required this.clock,
    required this.posizione,
    required super.child,
  });

  final Listenable? clock;
  final Offset Function() posizione;

  @override
  RenderFractionalTranslation createRenderObject(BuildContext context) =>
      RenderSpostamentoScheda(clock, posizione);

  @override
  void updateRenderObject(
      BuildContext context, covariant RenderSpostamentoScheda renderObject) {
    renderObject.aggiorna(clock, posizione);
  }
}

class RenderSpostamentoScheda extends RenderFractionalTranslation {
  RenderSpostamentoScheda(this._clock, this._posizione)
      : super(translation: _posizione());

  Listenable? _clock;
  Offset Function() _posizione;

  void aggiorna(Listenable? clock, Offset Function() posizione) {
    if (_clock != clock) {
      if (attached) _clock?.removeListener(_tick);
      _clock = clock;
      if (attached) _clock?.addListener(_tick);
    }
    _posizione = posizione;
    _tick();
  }

  void _tick() => translation = _posizione();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clock?.addListener(_tick);
    _tick();
  }

  @override
  void detach() {
    _clock?.removeListener(_tick);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (translation.dx.abs() < 1) super.paint(context, offset);
  }
}
