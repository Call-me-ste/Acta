import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// La finestra cambia altezza. La griglia mantiene gli stessi vincoli e sposta
/// le celle nel painter, così la lista sotto segue il gesto senza ricostruirsi.
class MonthResizeViewport extends StatelessWidget {
  const MonthResizeViewport({
    super.key,
    required this.progresso,
    required this.altezza,
    required this.altezzaMassima,
    required this.child,
  });

  final Animation<double> progresso;
  final double Function(double) altezza;
  final double altezzaMassima;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progresso,
        builder: (_, child) =>
            SizedBox(height: altezza(progresso.value), child: child),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: altezzaMassima,
            maxHeight: altezzaMassima,
            child: child,
          ),
        ),
      );
}

class MonthResizeDivider extends StatelessWidget {
  const MonthResizeDivider({
    super.key,
    required this.progresso,
    required this.colore,
  });

  final Animation<double> progresso;
  final Color colore;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progresso,
        builder: (_, __) => Divider(
            height: 1, color: Color.lerp(colore, null, progresso.value)),
      );
}

class MonthResizeSpacer extends StatelessWidget {
  const MonthResizeSpacer({
    super.key,
    required this.progresso,
    required this.altezza,
    required this.occupato,
  });

  final Animation<double> progresso;
  final double Function(double) altezza;
  final double occupato;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progresso,
        builder: (_, __) => SizedBox(
          height:
              (altezza(progresso.value) - occupato).clamp(0.0, double.infinity),
        ),
      );
}

/// A pagina in cima, soltanto il verso che ridimensiona ruba il gesto allo scroll.
class MonthResizeHandle extends StatelessWidget {
  const MonthResizeHandle({
    super.key,
    required this.expanded,
    required this.gesture,
    required this.onClose,
  });

  final ValueListenable<bool> expanded;
  final Widget Function(Widget) gesture;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
        child: ValueListenableBuilder<bool>(
          valueListenable: expanded,
          builder: (_, esteso, child) =>
              esteso ? child! : const SizedBox.shrink(),
          child: gesture(Center(
            child: IconButton(
              key: const ValueKey('compatta-celle-mese'),
              tooltip: 'Compatta celle',
              onPressed: onClose,
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
          )),
        ),
      );
}

class MonthResizeGesture extends StatefulWidget {
  const MonthResizeGesture({
    super.key,
    required this.expanded,
    required this.inMovimento,
    required this.scroll,
    required this.onStart,
    required this.onUpdate,
    required this.onSettle,
    required this.child,
    this.fineGriglia = false,
  });

  final ValueListenable<bool> expanded;
  final bool Function() inMovimento;
  final ScrollController scroll;
  final VoidCallback onStart;
  final ValueChanged<double> onUpdate;
  final ValueChanged<bool> onSettle;
  final Widget child;
  final bool fineGriglia;

  @override
  State<MonthResizeGesture> createState() => _MonthResizeGestureState();
}

class _MonthResizeGestureState extends State<MonthResizeGesture> {
  static const double _distance = 44;
  static const double _fling = 400;
  double _travel = 0;
  bool? _wasExpanded;

  void _start(DragStartDetails _) {
    _travel = 0;
    _wasExpanded = widget.expanded.value;
    widget.onStart();
  }

  void _update(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    _travel += delta;
    widget.onUpdate(delta);
  }

  void _end(DragEndDetails details) {
    final expanded = _wasExpanded;
    _wasExpanded = null;
    if (expanded == null) return;
    final direction = expanded ? -1 : 1;
    final switched = _travel * direction >= _distance ||
        (details.primaryVelocity ?? 0) * direction >= _fling;
    widget.onSettle(switched ? !expanded : expanded);
  }

  void _cancel() {
    final expanded = _wasExpanded;
    _wasExpanded = null;
    if (expanded != null) widget.onSettle(expanded);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: widget.expanded,
        builder: (context, expanded, child) => Semantics(
          customSemanticsActions: widget.fineGriglia
              ? null
              : {
                  CustomSemanticsAction(
                    label: expanded ? 'Compatta celle' : 'Estendi celle',
                  ): () => widget.onSettle(!expanded),
                },
          child: child,
        ),
        child: RawGestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          gestures: {
            _MonthVerticalDrag:
                GestureRecognizerFactoryWithHandlers<_MonthVerticalDrag>(
              _MonthVerticalDrag.new,
              (gesture) => gesture
                ..scroll = widget.scroll
                ..daFineGriglia = widget.fineGriglia
                ..abilitato =
                    (() => !widget.fineGriglia || widget.expanded.value)
                ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
                ..downward = (() => !widget.expanded.value)
                ..inMovimento = widget.inMovimento
                ..dragStartBehavior = DragStartBehavior.down
                ..onlyAcceptDragOnThreshold = true
                ..onStart = (details) {
                  gesture.annullato = false;
                  _start(details);
                }
                ..onUpdate = _update
                ..onEnd = (details) {
                  if (gesture.annullato) {
                    _cancel();
                  } else {
                    _end(details);
                  }
                }
                ..onCancel = _cancel,
            ),
          },
          child: widget.child,
        ),
      );
}

class _MonthVerticalDrag extends VerticalDragGestureRecognizer {
  late ScrollController scroll;
  late bool daFineGriglia;
  late bool Function() abilitato;
  late bool Function() downward;
  late bool Function() inMovimento;
  bool annullato = false;

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) annullato = true;
    super.handleEvent(event);
  }

  @override
  bool isPointerAllowed(PointerEvent event) =>
      abilitato() &&
      scroll.hasClients &&
      (daFineGriglia || scroll.offset <= scroll.position.minScrollExtent + 1) &&
      super.isPointerAllowed(event);

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      (inMovimento() ||
          (downward() ? globalDistanceMoved > 0 : globalDistanceMoved < 0)) &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}
