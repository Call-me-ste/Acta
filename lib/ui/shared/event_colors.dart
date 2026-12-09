import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/categories/category_controller.dart';
import '../../features/todos/domain/todo.dart';
import '../../features/events/domain/event_occurrence.dart';
import '../../features/palette/domain/palette.dart';
import '../../features/palette/palette_controller.dart';
import '../../features/settings/app_settings_controller.dart';
import '../../theme/color_resolver.dart';

/// La palette attiva su questo device.
///
/// Un solo punto di verità: le pagine non conoscono `ColorResolver` né gli id
/// delle palette, chiedono il colore e basta. Cambiare palette si vede subito
/// ovunque perché tutti passano da qui.
Palette activePalette(BuildContext context) {
  return elementPalette(context)!;
}

Palette? elementPalette(BuildContext context) {
  final id = context.select<AppSettingsController?, String?>(
    (settings) => settings?.activePaletteId,
  );
  return context.select<PaletteController?, Palette?>(
    (palettes) => palettes?.resolve(id),
  );
}

Color? storedElementColor(BuildContext context, String? hex) =>
    storedElementColorFor(elementPalette(context), hex);

Color? storedElementColorFor(Palette? palette, String? hex) {
  final colore = ColorResolver.hexToColor(hex);
  return colore == null ? null : ColorResolver.styledElement(colore, palette);
}

/// Il colore di un'occorrenza: l'hex scelto a mano vince sull'indice nella
/// palette, e in tema scuro la tinta si schiarisce.
Color occurrenceColor(BuildContext context, EventOccurrence occurrence) {
  return occurrenceColorFor(
    activePalette(context),
    Theme.of(context).brightness,
    occurrence,
  );
}

Color occurrenceColorFor(
    Palette palette, Brightness brightness, EventOccurrence occurrence) {
  return ColorResolver.elementColor(
    palette: palette,
    brightness: brightness,
    index: occurrence.colorIndex,
    customHex: occurrence.event.colorHex,
  );
}

/// Il colore di un todo, o `null` se non ne ha uno: un todo senza colore resta
/// neutro, non prende il primo della palette.
Color? todoColor(BuildContext context, int? index) {
  if (index == null) return null;
  return ColorResolver.elementColor(
    palette: activePalette(context),
    brightness: Theme.of(context).brightness,
    index: index,
  );
}

/// Prima categoria con colore valido, nell'ordine salvato. Il colore del To do
/// rimane il ripiego quando nessuna delle categorie fornisce un colore.
Color? todoCategoryColor(BuildContext context, Todo todo) {
  if (todo.categoryIds.isNotEmpty) {
    final categories = context.watch<CategoryController?>();
    final palette = elementPalette(context);
    for (final id in todo.categoryIds) {
      final color =
          storedElementColorFor(palette, categories?.byId(id)?.colorHex);
      if (color != null && color.a > 0) return color;
    }
  }
  return todoColor(context, todo.colorIndex);
}
