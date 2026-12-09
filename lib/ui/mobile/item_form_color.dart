import '../../features/categories/domain/category.dart';
import '../../theme/event_palette.dart';

/// Il colore della prima categoria con una tinta, adattato al tipo di elemento.
/// Gli eventi salvano la tinta iniziale. Le To do possono seguire la categoria
/// anche quando il suo colore non corrisponde a un indice della tavolozza.
({int? index, String? hex})? coloreDellaCategoria({
  required bool evento,
  required Iterable<ItemCategory> categorie,
}) {
  for (final categoria in categorie) {
    if (categoria.colorHex.isEmpty) continue;
    if (evento) return (index: null, hex: categoria.colorHex);
    final index = EventPalette.indexOf(categoria.colorHex);
    if (index >= 0) return (index: index, hex: null);
  }
  return null;
}
